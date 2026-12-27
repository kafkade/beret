import Foundation

/// The result of the launch self-check.
enum SelfCheckResult: Equatable, Sendable {
    case passed
    case failed(SelfCheckFailure)
}

/// The only boundary that knows MenuBarAgent's Accessibility shape and how items are
/// moved (ADR 0001, contracts/item-controller.md). One implementation per macOS
/// behaviour. Applying moves (T052) joins this protocol in its task; change events come
/// from `BarWatcher`, and the divider from `BeretStatusItems`.
protocol ItemController: Sendable {
    /// Checks the tree looks as this controller expects. Failure means safe mode.
    func selfCheck() async -> SelfCheckResult

    /// One full read of the bar, right to left.
    func scan() async throws(SelfCheckFailure) -> BarScan

    /// Opens an item's primary menu or popover, or its native secondary menu, without
    /// moving the pointer (FR-011, FR-012). Runs off the scan queue.
    func activate(_ request: ActivationRequest) async throws(ActivationError) -> ActivationOutcome
}
