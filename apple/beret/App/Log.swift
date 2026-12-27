import os

/// beret's loggers (research R16). Item titles and descriptions are personal: log
/// them only with `privacy: .private`, and log a failure by the owning bundle ids
/// involved, never a listing of the bar.
enum Log {
    static let app = Logger(subsystem: "com.kafkade.beret", category: "app")
    static let menuBar = Logger(subsystem: "com.kafkade.beret", category: "menubar")
    static let mover = Logger(subsystem: "com.kafkade.beret", category: "mover")
    /// Intervals for the latency checks (SC-002): `panel.open`, `item.activate`.
    static let signposter = OSSignposter(subsystem: "com.kafkade.beret", category: "performance")
}
