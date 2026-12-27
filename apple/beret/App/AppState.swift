/// Why beret is showing everything instead of hiding anything.
enum SafeModeReason: Equatable, Sendable {
    case selfCheckFailed(SelfCheckFailure)
    case coreUnavailable
    /// beret couldn't observe the menu bar, so it wouldn't notice changes.
    case watcherUnavailable
}

/// beret's own state (data-model.md `AppState`). Hiding and moving happen only in
/// `ready` and `applying`.
enum AppPhase: Equatable, Sendable {
    case untrusted
    case selfCheck
    case ready
    case applying
    case safeMode(SafeModeReason)

    /// Whether beret may hide items in this phase. Anything else holds the divider at 0.
    var allowsHiding: Bool {
        self == .ready || self == .applying
    }

    /// The transitions in the data model. Losing permission is always allowed.
    func canMove(to next: AppPhase) -> Bool {
        switch (self, next) {
        case (_, .untrusted): true
        case (.untrusted, .selfCheck): true
        // A session that couldn't start (its watcher failed) shows everything.
        case (.untrusted, .safeMode): true
        case (.selfCheck, .ready), (.selfCheck, .safeMode): true
        case (.ready, .applying), (.applying, .ready): true
        case (.ready, .safeMode), (.applying, .safeMode): true
        case (.safeMode, .selfCheck): true
        default: false
        }
    }
}
