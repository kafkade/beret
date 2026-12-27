import BeretKit
import Dispatch
import Synchronization

/// What the panel saw when it was drawn, so a press can refuse a bar that has changed
/// since instead of guessing which item was meant.
struct ActivationRequest: Sendable, Equatable {
    var identity: ItemIdentity
    /// How many items the owning app had in the bar when the panel was drawn.
    var appItemCount: Int
    /// The item's AX identifier when the panel was drawn.
    var axIdentifier: String?
    /// The owning process when the panel was drawn: a relaunched app has new items.
    var pid: Int32
    /// The element the panel showed. When present, only that element is pressed:
    /// siblings that swapped places or changed titles can't be confused.
    var token: ElementToken?
    /// Open the secondary (right-click) menu instead of the primary action.
    var secondary: Bool
    /// The person's opt-in to simulated secondary clicks (data-model.md
    /// `Settings.secondary_click_opt_in`).
    var secondaryClickOptIn: Bool
    /// The trust generation the request was made in; stale requests are dropped.
    var generation: Int
}

enum ActivationOutcome: Equatable, Sendable {
    case opened
    /// The app didn't answer within the timeout; its menu may be open. Not retried.
    case uncertain
}

enum ActivationError: Error, Equatable, Sendable {
    /// The owning app's items changed since the panel was drawn.
    case barChanged
    case notFound
    /// The item offers no native secondary menu and the opt-in is off (FR-012).
    case needsSecondaryClickOptIn
    /// The opt-in is on, but simulated clicks arrive with spec 001 task T061.
    case simulatedClickUnavailable
    /// Access was lost or the request belongs to an earlier trust generation.
    case accessibilityLost
    case stale
    case unreadable(AXReadError)
    case failed(code: Int32)
}

/// beret's trust generation: bumped whenever Accessibility access is lost, so work
/// started before that is dropped.
final class TrustGeneration: Sendable {
    private let value = Atomic<Int>(0)

    var current: Int { value.load(ordering: .acquiring) }

    @discardableResult
    func bump() -> Int {
        value.add(1, ordering: .acquiringAndReleasing).newValue
    }
}

/// Finds an item by identity with beret-core's rules (crates/beret-core/src/identity.rs):
/// an AX identifier counts only when non-empty and unique within the app, and every item
/// of the app takes an ordinal, right to left.
enum ItemLocator {
    static func locate(_ request: ActivationRequest, in scan: BarScan) throws(ActivationError) -> ScannedItem {
        if let token = request.token {
            // The element the panel showed, or nothing: never a lookalike.
            guard let item = scan.items.first(where: { $0.token == token }), item.pid == request.pid else {
                throw .barChanged
            }
            return item
        }
        let appItems = scan.items.filter { $0.bundleID == request.identity.bundleId }
        guard appItems.count == request.appItemCount else { throw .barChanged }

        // Strings compare byte for byte, as in beret-core.
        func usableAX(_ item: ScannedItem) -> String? {
            guard let identifier = item.axIdentifier, !identifier.isEmpty else { return nil }
            let count = appItems.count(where: { $0.axIdentifier.sameBytes(as: identifier) })
            return count == 1 ? identifier : nil
        }

        let item: ScannedItem
        switch request.identity.key {
        case .ax(let identifier):
            guard let match = appItems.first(where: { usableAX($0).sameBytes(as: identifier) }) else {
                throw .notFound
            }
            item = match
        case .ordinal(let position):
            guard Int(position) < appItems.count else { throw .notFound }
            item = appItems[Int(position)]
            // An item with a usable identifier would have an `ax` identity, not this one.
            guard usableAX(item) == nil else { throw .barChanged }
        }
        guard item.pid == request.pid, item.axIdentifier.sameBytes(as: request.axIdentifier) else {
            throw .barChanged
        }
        return item
    }

    /// The Accessibility action for a request (FR-011, FR-012). A native `AXShowMenu` is
    /// not a simulated click, so it needs no opt-in (contracts/item-controller.md).
    static func action(for request: ActivationRequest, item: ScannedItem) throws(ActivationError) -> String {
        guard request.secondary else { return "AXPress" }
        if item.actions.contains("AXShowMenu") { return "AXShowMenu" }
        throw request.secondaryClickOptIn ? .simulatedClickUnavailable : .needsSecondaryClickOptIn
    }
}

/// Presses items on its own serial queue: `AXPress` blocks while the opened menu is
/// showing, so it must never run on the main thread or the scan queue (research R9).
/// Each press reads the bar afresh and acts on the element it located in that read.
actor ActivationWorker {
    private let queue = DispatchSerialQueue(label: "com.kafkade.beret.activation")
    private let source: any AXTreeSource
    private let beretBundleID: String
    private let generation: TrustGeneration

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    init(source: any AXTreeSource, beretBundleID: String, generation: TrustGeneration) {
        self.source = source
        self.beretBundleID = beretBundleID
        self.generation = generation
    }

    func activate(_ request: ActivationRequest) throws(ActivationError) -> ActivationOutcome {
        dispatchPrecondition(condition: .notOnQueue(.main))
        guard request.generation == generation.current else { throw .stale }
        let read: any AXActionRead
        let scan: BarScan
        do throws(AXReadError) {
            read = try source.readForAction()
        } catch .apiDisabled {
            throw .accessibilityLost
        } catch {
            throw .unreadable(error)
        }
        do throws(SelfCheckFailure) {
            scan = try BarParser.parse(read.root, beretBundleID: beretBundleID)
        } catch {
            throw .barChanged
        }
        let item = try ItemLocator.locate(request, in: scan)
        let action = try ItemLocator.action(for: request, item: item)
        guard request.generation == generation.current else { throw .stale }

        let signpost = Log.signposter.beginInterval("item.activate.ax")
        defer { Log.signposter.endInterval("item.activate.ax", signpost) }
        switch read.perform(action, at: item.path) {
        case .done: return .opened
        case .uncertain: return .uncertain
        case .apiDisabled: throw .accessibilityLost
        case .failed(let code): throw .failed(code: code)
        }
    }
}
