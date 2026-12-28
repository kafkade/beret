import AppKit
import ApplicationServices

/// What happened to the bar. Several changes in quick succession arrive as one set.
enum BarChange: Hashable, Sendable {
    case layout
    case apps
    case screens
}

/// Collects change signals and emits them once, `delay` after the first signal of a
/// burst (research R5). Triggered by events only: nothing runs while the bar is
/// quiet.
@MainActor
final class ChangeCoalescer {
    typealias Scheduler = @MainActor (Duration, @escaping @MainActor () -> Void) -> Void

    private let delay: Duration
    private let schedule: Scheduler
    private let emit: @MainActor (Set<BarChange>) -> Void
    private var pending: Set<BarChange> = []

    init(
        delay: Duration = .milliseconds(150),
        schedule: @escaping Scheduler = { delay, work in
            let (seconds, attoseconds) = delay.components
            let interval = Double(seconds) + Double(attoseconds) / 1e18
            DispatchQueue.main.asyncAfter(deadline: .now() + interval) { MainActor.assumeIsolated(work) }
        },
        emit: @escaping @MainActor (Set<BarChange>) -> Void
    ) {
        self.delay = delay
        self.schedule = schedule
        self.emit = emit
    }

    func signal(_ change: BarChange) {
        let first = pending.isEmpty
        pending.insert(change)
        guard first else { return }
        schedule(delay) { [weak self] in
            guard let self else { return }
            let changes = pending
            pending = []
            emit(changes)
        }
    }
}

/// Watches the bar without polling: an `AXObserver` on MenuBarAgent, app launches
/// and quits, and display changes (research R5). `AXValueChanged` (clock ticks) is
/// deliberately not observed. The observer is created and registered on a background
/// queue (no Accessibility calls on the main thread); only its run-loop source lives on
/// the main run loop, and its callback just signals.
@MainActor
final class BarWatcher {
    private var observer: ObserverBox?
    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []
    private var continuation: AsyncStream<Set<BarChange>>.Continuation?
    /// The MenuBarAgent process the observer is attached to (or being attached to).
    private var agentPID: pid_t?
    /// launchd restarts MenuBarAgent without NSWorkspace's launch and quit notifications
    /// (spike #13), but `runningApplications` changes are reported for it.
    private var appsObservation: NSKeyValueObservation?
    /// The kernel's exit event for the watched MenuBarAgent: the one quit signal that
    /// doesn't depend on NSWorkspace (spike #13).
    private var exitSource: DispatchSourceProcess?
    /// The watched process has exited (it may linger as a zombie, which `kill(pid, 0)`
    /// still accepts).
    private var exitedPID: pid_t?
    /// Identifies the current recovery sequence; bumped to cancel it.
    private var returnWait = 0
    /// MenuBarAgent quit or was replaced: beret shows everything quietly and keeps trying
    /// to attach until the recovery sequence ends. Cleared once an observer attaches.
    private var recovering = false
    /// The recovery sequence has run out: a setup still in flight reports the outcome.
    private var recoveryExpired = false
    private let setupQueue = DispatchQueue(label: "com.kafkade.beret.observer")
    private var setupGeneration = 0
    private lazy var coalescer = ChangeCoalescer { [weak self] changes in
        self?.continuation?.yield(changes)
    }

    /// Called when registering the observer finds Accessibility access refused.
    var onAccessibilityLost: (@MainActor () -> Void)?
    /// Called when the observer can't be set up for another reason: beret wouldn't
    /// notice changes, so the caller shows everything.
    var onUnavailable: (@MainActor () -> Void)?
    /// Called when MenuBarAgent quits: beret shows everything quietly while it waits for
    /// launchd to start it again; `onUnavailable` follows only if it doesn't return.
    var onAgentGone: (@MainActor () -> Void)?
    /// Called once the observer is attached: only then can beret notice changes.
    var onAttached: (@MainActor () -> Void)?
    /// Numbers each attachment; bumped on every attach and detach.
    private(set) var attachment = 0
    var isAttached: Bool { observer != nil }

    func start() -> AsyncStream<Set<BarChange>> {
        let (stream, continuation) = AsyncStream<Set<BarChange>>.makeStream(bufferingPolicy: .bufferingNewest(1))
        self.continuation = continuation
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            let token = workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    // Any app launching or quitting is a cheap moment to check on the agent.
                    self?.reconcile()
                    self?.coalescer.signal(.apps)
                }
            }
            tokens.append((workspace, token))
        }
        let screens = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.coalescer.signal(.screens) }
        }
        tokens.append((NotificationCenter.default, screens))
        appsObservation = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.reconcile() }
            }
        }
        if let pid = Self.currentAgentPID() {
            observeAgent(pid: pid)
        } else {
            // No menu bar agent: say so. Its return is picked up by reconcile().
            Log.menuBar.error("MenuBarAgent isn't running.")
            onUnavailable?()
        }
        coalescer.signal(.layout)
        return stream
    }

    func stop() {
        for (center, token) in tokens { center.removeObserver(token) }
        tokens = []
        appsObservation?.invalidate()
        appsObservation = nil
        exitSource?.cancel()
        exitSource = nil
        agentPID = nil
        recovering = false
        recoveryExpired = false
        returnWait += 1
        setupGeneration += 1
        removeObserver()
        continuation?.finish()
        continuation = nil
    }

    fileprivate func agentChanged() {
        coalescer.signal(.layout)
    }

    private static func currentAgentPID() -> pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: LiveAXTreeSource.agentBundleID)
            .first?.processIdentifier
    }

    /// Whether `pid` is still the MenuBarAgent to watch. The running-apps list can briefly
    /// omit MenuBarAgent while it keeps running (seen in the UI tests), so a missing entry
    /// counts as a quit only once the process is gone: its exit event arrived, or it no
    /// longer exists.
    private func isCurrentAgent(_ pid: pid_t) -> Bool {
        if exitedPID == pid { return false }
        let listed = Self.currentAgentPID()
        return listed == pid || (listed == nil && kill(pid, 0) == 0)
    }

    /// Follows the watched process's exit through the kernel: an event, not polling.
    private func watchExit(of pid: pid_t) {
        exitSource?.cancel()
        let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.continuation != nil else { return }
                self.exitedPID = pid
                // Even if nothing is attached or in flight (a setup gave up), the exit must
                // start the bounded checks: the relaunch may not be reported.
                self.beginRecovery()
                self.reconcile()
            }
        }
        exitSource = source
        source.resume()
    }

    /// Brings the observer in line with MenuBarAgent's current process. Called on every
    /// app launch or quit, on `runningApplications` changes, on each recovery check and
    /// after a setup that lost its process. Cheap when nothing changed.
    private func reconcile() {
        // A check queued before stop() must not attach anything afterwards.
        guard continuation != nil else { return }
        var current = Self.currentAgentPID()
        // Still listed but already exited: gone.
        if let listed = current, listed == exitedPID { current = nil }
        // Briefly missing from the list but still running: not gone.
        if current == nil, let agentPID, isCurrentAgent(agentPID) { current = agentPID }
        if current != agentPID {
            // Quit, or replaced by a new process (launchd restarts it without telling
            // apps, spike #13): never stay ready without an observer. Show everything
            // quietly first, then attach to the new one when there is one.
            let wasWatching = agentPID != nil
            setupGeneration += 1
            removeObserver()
            agentPID = nil
            if wasWatching {
                Log.menuBar.notice("MenuBarAgent \(current == nil ? "quit" : "was replaced", privacy: .public); showing everything until it's watched again.")
                onAgentGone?()
                beginRecovery()
            }
        }
        // Attach to the current process unless a setup for it is in flight or done.
        if let current, agentPID == nil {
            observeAgent(pid: current)
        }
    }

    /// launchd restarts MenuBarAgent within about a second, but its return isn't always
    /// reported and its window can come later. So reconcile a few more times after the
    /// event: a bounded sequence (about 16 s), not polling. If nothing is attached when it
    /// ends, say so; a setup still in flight then reports the outcome itself.
    private func beginRecovery() {
        // A sequence that has run out doesn't stop a new event from starting another.
        guard !recovering || recoveryExpired else { return }
        recovering = true
        recoveryExpired = false
        returnWait += 1
        let wait = returnWait
        var elapsed = 0.0
        for delay in [0.25, 0.5, 1, 2, 4, 8] {
            elapsed += delay
            let last = delay == 8
            DispatchQueue.main.asyncAfter(deadline: .now() + elapsed) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, wait == self.returnWait, self.recovering else { return }
                    self.reconcile()
                    guard last else { return }
                    self.recoveryExpired = true
                    if self.observer == nil, self.agentPID == nil { self.giveUp() }
                }
            }
        }
    }

    /// A setup whose process is no longer current: nothing is attached or in flight
    /// afterwards, and the bounded checks (started here if needed) pick up the new one.
    private func discardSetup() {
        setupGeneration += 1
        removeObserver()
        agentPID = nil
        beginRecovery()
        reconcile()
    }

    private func giveUp() {
        recovering = false
        recoveryExpired = false
        Log.menuBar.error("MenuBarAgent isn't back, or can't be observed.")
        onUnavailable?()
    }

    /// Creates the observer on one MenuBarAgent process. A new agent may not have its
    /// window yet, so a failed setup is tried again twice, 0.5 s apart, while the process
    /// is still the current one.
    private func observeAgent(pid: pid_t, attempt: Int = 1) {
        removeObserver()
        setupGeneration += 1
        let generation = setupGeneration
        agentPID = pid
        if exitedPID != pid { exitedPID = nil }
        watchExit(of: pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let refconAddress = UInt(bitPattern: refcon)
        setupQueue.async {
            let result = Self.makeObserver(pid: pid, refcon: UnsafeMutableRawPointer(bitPattern: refconAddress))
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // A setup that finished after stop() or a newer setup changes nothing.
                    guard generation == self.setupGeneration else { return }
                    // The process changed while this was being set up: drop this setup and
                    // keep the bounded checks going until a current one attaches.
                    guard self.isCurrentAgent(pid) else {
                        self.discardSetup()
                        return
                    }
                    switch result {
                    case .success(let box):
                        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(box.observer), .commonModes)
                        self.observer = box
                        self.attachment += 1
                        self.recovering = false
                        self.recoveryExpired = false
                        self.returnWait += 1
                        Log.menuBar.notice("Watching MenuBarAgent (pid \(pid, privacy: .public)).")
                        self.onAttached?()
                        // Catch up on anything that changed before the observer was attached.
                        self.coalescer.signal(.layout)
                    case .failure(.apiDisabled):
                        self.onAccessibilityLost?()
                    case .failure(let error) where attempt < 3:
                        Log.menuBar.notice("MenuBarAgent isn't ready to observe (\(String(describing: error), privacy: .public)); trying again.")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            MainActor.assumeIsolated {
                                guard generation == self.setupGeneration else { return }
                                guard self.isCurrentAgent(pid) else {
                                    self.discardSetup()
                                    return
                                }
                                self.observeAgent(pid: pid, attempt: attempt + 1)
                            }
                        }
                    case .failure(let error):
                        // Forget it, so the next recovery check or app launch or quit tries again.
                        self.agentPID = nil
                        if self.recovering, !self.recoveryExpired {
                            Log.menuBar.notice("MenuBarAgent can't be observed yet (\(String(describing: error), privacy: .public)); still waiting.")
                        } else if self.recovering {
                            self.giveUp()
                        } else {
                            Log.menuBar.error("Couldn't observe MenuBarAgent: \(String(describing: error), privacy: .public)")
                            self.onUnavailable?()
                        }
                    }
                }
            }
        }
    }

    private nonisolated static func makeObserver(
        pid: pid_t, refcon: UnsafeMutableRawPointer?
    ) -> Result<ObserverBox, AXReadError> {
        var created: AXObserver?
        let error = AXObserverCreate(pid, barWatcherCallback, &created)
        guard error == .success, let created else {
            return .failure(error == .apiDisabled ? .apiDisabled : .failed(code: error.rawValue))
        }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1.0)
        var targets = [app]
        var windows: CFTypeRef?
        let windowsError = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows)
        if windowsError == .apiDisabled { return .failure(.apiDisabled) }
        guard let window = (windows as? [AXUIElement])?.first else {
            return .failure(.failed(code: windowsError.rawValue))
        }
        targets.append(window)
        // Layout changes are what the watcher relies on: they must register on at least
        // one target. Creation and destruction are extra signals, registered if offered.
        var layoutObserved = false
        var lastError = AXError.success
        for target in targets {
            for name in [kAXLayoutChangedNotification, kAXUIElementDestroyedNotification, kAXCreatedNotification] {
                let error = AXObserverAddNotification(created, target, name as CFString, refcon)
                switch error {
                case .success, .notificationAlreadyRegistered:
                    if name == kAXLayoutChangedNotification { layoutObserved = true }
                case .apiDisabled:
                    return .failure(.apiDisabled)
                default:
                    lastError = error
                }
            }
        }
        guard layoutObserved else { return .failure(.failed(code: lastError.rawValue)) }
        return .success(ObserverBox(observer: created))
    }

    private func removeObserver() {
        guard let observer else { return }
        attachment += 1
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer.observer), .commonModes)
        self.observer = nil
    }
}

/// Carries an `AXObserver` from the setup queue to the main actor; it isn't used on
/// both at once.
private struct ObserverBox: @unchecked Sendable {
    let observer: AXObserver
}

/// Runs on the main run loop, where the observer's source was added.
private func barWatcherCallback(
    _ observer: AXObserver, _ element: AXUIElement, _ notification: CFString, _ refcon: UnsafeMutableRawPointer?
) {
    guard let refcon else { return }
    let watcher = Unmanaged<BarWatcher>.fromOpaque(refcon).takeUnretainedValue()
    MainActor.assumeIsolated { watcher.agentChanged() }
}
