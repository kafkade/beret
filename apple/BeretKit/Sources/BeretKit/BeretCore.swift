import Dispatch
import Synchronization

/// What every `BeretCore` call can throw.
public enum BeretCoreError: Error, Equatable, Sendable {
    /// The core rejected the input.
    case core(BeretError)
    /// The core panicked, in this call or earlier in this process. The app treats
    /// this like any other unexpected failure: it shows every icon (safe mode).
    case coreUnavailable
}

/// The only way app code calls the Rust core (ADR 0002). Calls run on this actor,
/// never on the main actor, one at a time, and only when the bar's item set or the
/// layout changes, never per event.
public actor BeretCore {
    /// Process-wide, because every instance shares the same Rust library. Once set,
    /// it stays set until the process ends.
    private static let unavailable = Mutex(false)

    public init() {}

    /// The `beret-core` version.
    public func version() throws -> String {
        try call { try coreVersion() }
    }

    /// The layout schema version this build reads and writes.
    public func schemaVersion() throws -> UInt32 {
        try call { try currentSchemaVersion() }
    }

    /// Rejects unknown schema versions and duplicate items.
    public func validate(_ layout: Layout) throws {
        try call { try validateLayout(layout: layout) }
    }

    /// Identities for the bar's items, passed right to left.
    public func identities(for items: [RawItem]) throws -> [ItemIdentity] {
        try call { try assignIdentities(items: items) }
    }

    /// Saved identities against the live bar's.
    public func match(saved: [ItemIdentity], live: [ItemIdentity]) throws -> [Match] {
        try call { try matchIdentities(saved: saved, live: live) }
    }

    /// Runs one synchronous core call. A `BeretError` becomes `.core`; anything else
    /// is a panic or a UniFFI internal failure, so the core is unavailable from then
    /// on. Nothing is logged here: callers log without item data.
    func call<T: Sendable>(_ body: @Sendable () throws -> T) throws -> T {
        dispatchPrecondition(condition: .notOnQueue(.main))
        if Self.unavailable.withLock({ $0 }) {
            throw BeretCoreError.coreUnavailable
        }
        do {
            return try body()
        } catch let error as BeretError {
            throw BeretCoreError.core(error)
        } catch {
            Self.unavailable.withLock { $0 = true }
            throw BeretCoreError.coreUnavailable
        }
    }
}
