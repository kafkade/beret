import AppKit
import ApplicationServices

/// Whether beret has the Accessibility permission, without polling (research R7): read
/// at launch, then re-read when macOS posts `com.apple.accessibility.api` or when a read
/// reports access refused. Each prompt to re-check reads once now and once 250 ms later,
/// because the notification can arrive just before the change takes effect.
@MainActor
final class TrustMonitor {
    typealias Scheduler = @MainActor (Duration, @escaping @MainActor () -> Void) -> Void

    private(set) var isTrusted: Bool
    var onChange: (@MainActor (Bool) -> Void)?

    private let readTrust: @MainActor () -> Bool
    private let schedule: Scheduler
    private var followUpPending = false
    private var token: NSObjectProtocol?

    init(
        readTrust: @escaping @MainActor () -> Bool = { AXIsProcessTrusted() },
        schedule: @escaping Scheduler = { delay, work in
            let (seconds, attoseconds) = delay.components
            let interval = Double(seconds) + Double(attoseconds) / 1e18
            DispatchQueue.main.asyncAfter(deadline: .now() + interval) { MainActor.assumeIsolated(work) }
        }
    ) {
        self.readTrust = readTrust
        self.schedule = schedule
        isTrusted = readTrust()
    }

    func start() {
        token = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.recheck() }
        }
    }

    func stop() {
        if let token { DistributedNotificationCenter.default().removeObserver(token) }
        token = nil
    }

    /// Reads trust now and once more shortly after. Coalesced: one follow-up at a time.
    func recheck() {
        update()
        guard !followUpPending else { return }
        followUpPending = true
        schedule(.milliseconds(250)) { [weak self] in
            guard let self else { return }
            followUpPending = false
            update()
        }
    }

    /// Reads trust now and again 250 ms later, then reports the later reading. Used after
    /// a refusal, to decide whether to start again.
    func verify(_ done: @escaping @MainActor (Bool) -> Void) {
        update()
        schedule(.milliseconds(250)) { [weak self] in
            guard let self else { return }
            update()
            done(isTrusted)
        }
    }

    private func update() {
        let trusted = readTrust()
        guard trusted != isTrusted else { return }
        isTrusted = trusted
        onChange?(trusted)
    }
}
