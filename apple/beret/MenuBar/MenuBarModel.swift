import BeretKit
import Observation

/// An item's state for the panel and the editor (data-model.md `ItemState`).
enum ItemState: Equatable, Sendable {
    case visible
    case hidden
    case overflowed
    case fixed
}

/// One item in the bar now (data-model.md `MenuBarItem`).
struct MenuBarItem: Equatable, Sendable, Identifiable {
    var identity: ItemIdentity
    var scanned: ScannedItem
    var state: ItemState

    var id: ItemIdentity { identity }
}

/// What beret knows about the bar right now. Reads happen through the controller,
/// off the main actor; identities come from the core only when the item set changes
/// (ADR 0002).
@MainActor
@Observable
final class MenuBarModel {
    private(set) var phase: AppPhase = .untrusted
    private(set) var items: [MenuBarItem] = []

    private let controller: any ItemController
    private let core: BeretCore
    /// The layout's Hidden set; empty until layouts exist (spec 001, US2).
    private let hiddenIdentities: @MainActor () -> Set<ItemIdentity>
    private var identityKeys: [IdentityInput] = []
    private var identities: [ItemIdentity] = []
    /// Bumped by `reset()`, so a read that finishes after access was lost is dropped.
    private var generation = 0
    /// The newest read started: an older read that finishes later never overwrites it.
    private var latestRead = 0

    /// Called when a read finds Accessibility access refused (research R7).
    var onAccessibilityLost: (@MainActor () -> Void)?

    init(
        controller: any ItemController,
        core: BeretCore,
        hiddenIdentities: @escaping @MainActor () -> Set<ItemIdentity> = { [] }
    ) {
        self.controller = controller
        self.core = core
        self.hiddenIdentities = hiddenIdentities
    }

    /// The launch self-check, then the first read. beret stays in `selfCheck` until that
    /// read is in, and becomes `ready` with no suspension after it, so the caller can
    /// confirm its watcher is still attached before anything acts on `ready`. Failure
    /// means safe mode: beret hides and moves nothing (FR-027).
    func start() async {
        move(to: .selfCheck)
        let started = generation
        let result = await controller.selfCheck()
        guard started == generation else { return }
        switch result {
        case .failed(.unreadable(.apiDisabled)):
            accessibilityLost()
        case .passed:
            guard await load(), started == generation, phase == .selfCheck else { return }
            move(to: .ready)
            let overflowed = items.filter { $0.state == .overflowed || $0.state == .hidden }.count
            Log.menuBar.notice(
                "Self-check passed: \(self.items.count) items, \(overflowed) in the overflow. Nothing is hidden or moved.")
        case .failed(let failure):
            Log.menuBar.error("Self-check failed; showing everything. \(String(describing: failure), privacy: .public)")
            move(to: .safeMode(.selfCheckFailed(failure)))
        }
    }

    /// Re-reads the bar. Called for each coalesced change.
    func refresh() async {
        guard phase == .ready || phase == .applying else { return }
        await load()
    }

    /// One read: the scan, then identities from the core when the item set changed.
    /// Returns whether its result was applied. Stale reads (access lost, or a newer read
    /// started) are dropped.
    @discardableResult
    private func load() async -> Bool {
        latestRead += 1
        let read = latestRead
        let started = generation
        let scan: BarScan
        do throws(SelfCheckFailure) {
            scan = try await controller.scan()
        } catch .unreadable(.apiDisabled) {
            guard started == generation else { return false }
            accessibilityLost()
            return false
        } catch {
            guard started == generation else { return false }
            Log.menuBar.error("The bar couldn't be read; showing everything. \(String(describing: error), privacy: .public)")
            move(to: .safeMode(.selfCheckFailed(error)))
            return false
        }
        guard started == generation, read == latestRead else { return false }
        let keys = scan.items.map { IdentityInput(bundleID: $0.bundleID, axIdentifier: $0.axIdentifier) }
        if keys != identityKeys {
            do {
                let assigned = try await core.identities(
                    for: keys.map { RawItem(bundleId: $0.bundleID, axIdentifier: $0.axIdentifier) })
                guard started == generation, read == latestRead else { return false }
                identities = assigned
                identityKeys = keys
            } catch {
                guard started == generation else { return false }
                Log.menuBar.error("The core is unavailable; showing everything.")
                move(to: .safeMode(.coreUnavailable))
                return false
            }
        }
        Log.menuBar.debug("Read the bar: \(scan.items.count) items.")
        let hidden = hiddenIdentities()
        items = zip(identities, scan.items).map { identity, scanned in
            MenuBarItem(identity: identity, scanned: scanned, state: Self.state(of: scanned, identity, hidden: hidden))
        }
        return true
    }

    /// Shows everything and stops reading until a new session (FR-027).
    func enterSafeMode(_ reason: SafeModeReason) {
        generation += 1
        items = []
        move(to: .safeMode(reason))
    }

    /// Forgets everything read so far: access was lost. In-flight reads are dropped.
    func reset() {
        generation += 1
        items = []
        identityKeys = []
        identities = []
        move(to: .untrusted)
    }

    private func accessibilityLost() {
        Log.menuBar.notice("Accessibility access is off; showing everything.")
        reset()
        onAccessibilityLost?()
    }

    static func state(of item: ScannedItem, _ identity: ItemIdentity, hidden: Set<ItemIdentity>) -> ItemState {
        if item.isFixed { return .fixed }
        guard item.placement == .inOverflow else { return .visible }
        return hidden.contains(identity) ? .hidden : .overflowed
    }

    private func move(to next: AppPhase) {
        guard phase.canMove(to: next) else {
            Log.app.fault("Refused phase change \(String(describing: self.phase)) → \(String(describing: next))")
            return
        }
        phase = next
    }
}

/// Compared byte for byte, as beret-core compares strings (Swift's `==` treats
/// canonically equivalent Unicode as equal).
private struct IdentityInput: Equatable {
    var bundleID: String
    var axIdentifier: String?

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.bundleID.sameBytes(as: rhs.bundleID) && lhs.axIdentifier.sameBytes(as: rhs.axIdentifier)
    }
}
