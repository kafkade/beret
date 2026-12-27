import Dispatch
import Foundation

/// `ItemController` for macOS 27 (ADR 0001). An actor on its own serial queue, so
/// every Accessibility call runs off the main thread, one at a time (research R4).
actor MenuBarAgent27Controller: ItemController {
    static let beretItemIdentifier = BeretStatusItems.itemIdentifier

    private let queue = DispatchSerialQueue(label: "com.kafkade.beret.accessibility")
    private let source: any AXTreeSource
    private let beretBundleID: String
    private let forceSelfCheckFailure: Bool
    private let activation: ActivationWorker

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    init(
        source: any AXTreeSource = LiveAXTreeSource(),
        beretBundleID: String = Bundle.main.bundleIdentifier ?? "com.kafkade.beret",
        generation: TrustGeneration = TrustGeneration(),
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        self.source = source
        self.beretBundleID = beretBundleID
        activation = ActivationWorker(source: source, beretBundleID: beretBundleID, generation: generation)
        #if DEBUG
            // quickstart Scenario 4: force safe mode in development builds only.
            forceSelfCheckFailure = environment["BERET_SELFCHECK_FAULT"] == "1"
        #else
            forceSelfCheckFailure = false
        #endif
    }

    func selfCheck() -> SelfCheckResult {
        dispatchPrecondition(condition: .notOnQueue(.main))
        if forceSelfCheckFailure {
            return .failed(.unexpectedElement(role: "BERET_SELFCHECK_FAULT"))
        }
        do throws(AXReadError) {
            let window = try source.readAgentWindow()
            switch BarParser.selfCheck(
                window, beretBundleID: beretBundleID, beretItemIdentifier: Self.beretItemIdentifier)
            {
            case .success: return .passed
            case .failure(let failure): return .failed(failure)
            }
        } catch {
            return .failed(.unreadable(error))
        }
    }

    func scan() throws(SelfCheckFailure) -> BarScan {
        dispatchPrecondition(condition: .notOnQueue(.main))
        let window: AXNode
        do throws(AXReadError) {
            window = try source.readAgentWindow()
        } catch {
            throw .unreadable(error)
        }
        return try BarParser.parse(window, beretBundleID: beretBundleID)
    }

    /// Hands off to the activation worker's own queue; this actor's queue stays free for
    /// scans while a menu is open.
    nonisolated func activate(_ request: ActivationRequest) async throws(ActivationError) -> ActivationOutcome {
        try await activation.activate(request)
    }
}
