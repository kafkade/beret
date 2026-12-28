import AppKit
import ApplicationServices

/// Whether beret has the Accessibility permission, without polling (research R7): read
/// at launch, then re-read when macOS posts `com.apple.accessibility.api`, when a read
/// reports access refused, and on events beret gets at no idle cost (spec 001 D7):
/// another app becoming active, the screens waking, the session becoming active or the
/// screen unlocking, and the panel opening. macOS doesn't always post the notification
/// (spike #13: not after `tccutil reset`), and someone revoking the permission in System
/// Settings switches apps right after. Each prompt to re-check reads once now and once
/// 250 ms later, because the notification can arrive just before the change takes effect.
@MainActor
final class TrustMonitor {
    typealias Scheduler = @MainActor (Duration, @escaping @MainActor () -> Void) -> Void

    private(set) var isTrusted: Bool
    var onChange: (@MainActor (Bool) -> Void)?

    private let readTrust: @MainActor () -> Bool
    private let schedule: Scheduler
    private var followUpPending = false
    /// Bumped by stop(): work scheduled before it does nothing.
    private var lifetime = 0
    private var token: NSObjectProtocol?
    private var workspaceTokens: [NSObjectProtocol] = []
    private var unlockToken: NSObjectProtocol?
    private let workspaceCenter: NotificationCenter

    init(
        readTrust: @escaping @MainActor () -> Bool = { AXIsProcessTrusted() },
        workspaceCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        schedule: @escaping Scheduler = { delay, work in
            let (seconds, attoseconds) = delay.components
            let interval = Double(seconds) + Double(attoseconds) / 1e18
            DispatchQueue.main.asyncAfter(deadline: .now() + interval) { MainActor.assumeIsolated(work) }
        }
    ) {
        self.readTrust = readTrust
        self.workspaceCenter = workspaceCenter
        self.schedule = schedule
        isTrusted = readTrust()
    }

    func start() {
        token = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.recheck() }
        }
        // Events beret gets anyway, never a timer (D7).
        let events: [Notification.Name] = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification,
        ]
        workspaceTokens = events.map { name in
            workspaceCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.recheck() }
            }
        }
        unlockToken = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.recheck() }
        }
    }

    func stop() {
        if let token { DistributedNotificationCenter.default().removeObserver(token) }
        if let unlockToken { DistributedNotificationCenter.default().removeObserver(unlockToken) }
        workspaceTokens.forEach { workspaceCenter.removeObserver($0) }
        token = nil
        unlockToken = nil
        workspaceTokens = []
        lifetime += 1
        followUpPending = false
    }

    /// Reads trust now and once more shortly after. Coalesced: one follow-up at a time.
    func recheck() {
        let life = lifetime
        update()
        // onChange may have stopped the monitor.
        guard life == lifetime, !followUpPending else { return }
        followUpPending = true
        schedule(.milliseconds(250)) { [weak self] in
            guard let self, life == lifetime else { return }
            followUpPending = false
            update()
        }
    }

    /// Reads trust now and again 250 ms later, then reports the later reading. Used after
    /// a refusal, to decide whether to start again.
    func verify(_ done: @escaping @MainActor (Bool) -> Void) {
        let life = lifetime
        update()
        guard life == lifetime else { return }
        schedule(.milliseconds(250)) { [weak self] in
            guard let self, life == lifetime else { return }
            update()
            guard life == lifetime else { return }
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
