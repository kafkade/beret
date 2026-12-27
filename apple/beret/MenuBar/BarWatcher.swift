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
            let token = workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let bundleID = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?
                    .bundleIdentifier
                MainActor.assumeIsolated {
                    if bundleID == LiveAXTreeSource.agentBundleID {
                        self?.observeAgent()
                    }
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
        observeAgent()
        coalescer.signal(.layout)
        return stream
    }

    func stop() {
        for (center, token) in tokens { center.removeObserver(token) }
        tokens = []
        setupGeneration += 1
        removeObserver()
        continuation?.finish()
        continuation = nil
    }

    fileprivate func agentChanged() {
        coalescer.signal(.layout)
    }

    /// (Re)creates the observer on MenuBarAgent, which can restart.
    private func observeAgent() {
        removeObserver()
        setupGeneration += 1
        let generation = setupGeneration
        guard
            let agent = NSRunningApplication.runningApplications(
                withBundleIdentifier: LiveAXTreeSource.agentBundleID
            ).first
        else {
            // No menu bar agent: say so. Its launch notification sets the observer up again.
            Log.menuBar.error("MenuBarAgent isn't running.")
            onUnavailable?()
            return
        }
        let pid = agent.processIdentifier
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let refconAddress = UInt(bitPattern: refcon)
        setupQueue.async {
            let result = Self.makeObserver(pid: pid, refcon: UnsafeMutableRawPointer(bitPattern: refconAddress))
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    // A setup that finished after stop() or a newer setup changes nothing.
                    guard generation == self.setupGeneration else { return }
                    switch result {
                    case .success(let box):
                        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(box.observer), .commonModes)
                        self.observer = box
                        self.attachment += 1
                        self.onAttached?()
                        // Catch up on anything that changed before the observer was attached.
                        self.coalescer.signal(.layout)
                    case .failure(.apiDisabled):
                        self.onAccessibilityLost?()
                    case .failure(let error):
                        Log.menuBar.error("Couldn't observe MenuBarAgent: \(String(describing: error), privacy: .public)")
                        self.onUnavailable?()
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
