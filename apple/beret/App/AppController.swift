import AppKit
import BeretKit

/// Owns beret's parts and the order things happen in (spec 001, US1):
/// untrusted → onboarding; trusted → a session: self-check → ready (or safe mode) →
/// watching. Every refusal or loss of access ends the session through one fail-safe
/// path that releases the divider first; a trust re-check then decides whether to start
/// a new one.
@MainActor
final class AppController {
    private let statusItems = BeretStatusItems()
    private let menu: BeretMenu
    private let trust = TrustMonitor()
    /// Identifies the current session; work from an earlier one is dropped.
    private let generation = TrustGeneration()
    private let store: LayoutStore = MemoryLayoutStore()
    private let hotkey = Hotkey()
    private let controller: MenuBarAgent27Controller
    private let model: MenuBarModel
    private let panel: PanelController
    private let startup = StartupWindows()
    private let notices = StartupWindows()
    private let settingsWindow = SettingsWindow()
    private var session: Int?
    private var watcher: BarWatcher?
    private var changesTask: Task<Void, Never>?
    /// Reads run one at a time, in the order asked for.
    private var readChain: Task<Void, Never>?
    private var hotkeySetupDone = false
    private var safeModeNoticeShown = false
    /// A read failed while the bar was changing: one recovery self-check is pending, and
    /// the notice waits for its result.
    private var recovering = false
    /// Ties each scheduled retry to the failure that scheduled it.
    private var recoveryToken = 0
    /// MenuBarAgent quit and the watcher is waiting for it: show everything, but no notice
    /// unless it doesn't come back.
    private var agentAway = false
    /// This session has been ready at least once (so a failed read is likely transient).
    private var wasReady = false
    /// Refusals since macOS last reported a trust change; stops a restart loop. Only a
    /// real trust change resets it, never a successful read.
    private var refusalsInARow = 0
    /// Identifies the latest refusal's re-check; an older one's answer is ignored.
    private var refusalCheck = 0

    init() {
        controller = MenuBarAgent27Controller(generation: generation)
        model = MenuBarModel(controller: controller, core: BeretCore())
        let store = store
        panel = PanelController(model: model, controller: controller, generation: generation) { store.settings }
        menu = BeretMenu(statusItem: statusItems.item)
    }

    func start() {
        // Opening the panel is also a moment to confirm the permission (D7).
        menu.onOpenPanel = { [weak self] in self?.openOrClosePanel() }
        menu.onSettings = { [weak self] in self?.showSettings() }
        hotkey.onPress = { [weak self] in self?.openOrClosePanel() }
        panel.isStatusItemWindow = { [weak self] window in window === self?.statusItems.item.button?.window }
        model.onAccessibilityLost = { [weak self] in self?.accessRefused() }
        panel.onAccessibilityLost = { [weak self] in self?.accessRefused() }
        panel.refreshBar = { [weak self] in await self?.refresh() }
        trust.onChange = { [weak self] trusted in
            guard let self else { return }
            if trusted {
                refusalsInARow = 0
                startSession()
            } else {
                endSession()
                startup.showAccessibilityOnboarding()
            }
        }
        trust.start()
        if trust.isTrusted {
            startSession()
        } else {
            Log.app.notice("Waiting for the Accessibility permission; nothing in the menu bar is changed.")
            startup.showAccessibilityOnboarding()
        }
        #if DEBUG
            // The Mac UI tests open Settings this way: beret's item may sit in the overflow.
            if ProcessInfo.processInfo.environment["BERET_OPEN_SETTINGS"] == "1" { showSettings() }
        #endif
    }

    private func openOrClosePanel() {
        if !panel.isOpen { trust.recheck() }
        panel.toggle()
    }

    func stop() {
        refusalCheck += 1
        endSession()
        trust.stop()
        hotkey.unregister()
    }

    private func startSession() {
        guard session == nil else { return }
        startup.close()
        let current = generation.bump()
        session = current
        let watcher = BarWatcher()
        watcher.onAccessibilityLost = { [weak self] in self?.accessRefused() }
        watcher.onUnavailable = { [weak self] in self?.watcherUnavailable(in: current) }
        watcher.onAgentGone = { [weak self] in self?.agentGone(in: current) }
        self.watcher = watcher
        let changes = watcher.start()
        // Read the bar only once changes can be noticed: never ready without a watcher.
        watcher.onAttached = { [weak self] in self?.watcherAttached(in: current, changes: changes) }
    }

    /// The observer is attached: run the self-check. On a later attachment (MenuBarAgent
    /// restarted), the change loop is already running, so only the self-check runs again.
    private func watcherAttached(in current: Int, changes: AsyncStream<Set<BarChange>>) {
        guard session == current, let attachment = watcher?.attachment else { return }
        agentAway = false
        Task { [weak self] in await self?.read(.selfCheck(attachment: attachment)) }
        guard changesTask == nil else { return }
        changesTask = Task { [weak self] in
            for await _ in changes {
                guard let self, session == current, !Task.isCancelled else { return }
                // In safe mode, a change is a chance to recover: check the bar afresh.
                if case .safeMode = model.phase, let attachment = watcher?.attachment {
                    await read(.selfCheck(attachment: attachment))
                } else {
                    await read(.refresh)
                }
            }
        }
    }

    private enum Read {
        /// Valid only while the observer attachment it was queued for is current. A retry
        /// is the one recovery check after a failed read; only its result shows the notice.
        case selfCheck(attachment: Int, retry: Bool = false)
        case refresh
    }

    private func attached(_ attachment: Int) -> Bool {
        watcher?.isAttached == true && watcher?.attachment == attachment
    }

    /// Every read of the bar, one at a time, each followed by the same fail-safe handling.
    private func read(_ kind: Read) async {
        guard let current = session else { return }
        let previous = readChain
        let model = model
        let task = Task { [weak self] in
            await previous?.value
            guard self?.session == current, !Task.isCancelled else { return }
            switch kind {
            case .selfCheck(let attachment, let retry):
                // Another check for this attachment already made beret ready: nothing to do
                // (and `ready → selfCheck` isn't a valid transition).
                if model.phase == .ready || model.phase == .applying { return }
                guard self?.attached(attachment) == true else {
                    // The observer changed since the retry was asked for; its own
                    // attachment runs a fresh check. Don't leave the retry pending.
                    if retry { self?.recovering = false }
                    return
                }
                await model.start()
                guard self?.session == current else { return }
                // The observer went away during the check: never ready without one.
                if self?.attached(attachment) != true {
                    if self?.watcher?.isAttached == true || self?.agentAway == true {
                        // Superseded (MenuBarAgent restarted): show everything quietly and
                        // let the current attachment's own check decide.
                        self?.quietSafeMode()
                    } else {
                        self?.enterSafeMode(.watcherUnavailable)
                    }
                    return
                }
            case .refresh:
                await model.refresh()
            }
            guard self?.session == current else { return }
            if case .selfCheck(_, retry: true) = kind {
                self?.afterRead(retry: true)
            } else {
                self?.afterRead()
            }
        }
        readChain = task
        await task.value
    }

    /// A read outside the watcher loop (the panel's), with the same handling after it.
    private func refresh() async {
        await read(.refresh)
    }

    /// The fail-safe path (FR-025): release the divider first, then drop the session's
    /// work and everything it read. Idempotent.
    private func endSession() {
        statusItems.setDividerLength(0)
        guard session != nil else { return }
        session = nil
        wasReady = false
        recovering = false
        agentAway = false
        generation.bump()
        changesTask?.cancel()
        changesTask = nil
        readChain?.cancel()
        readChain = nil
        watcher?.stop()
        watcher = nil
        model.reset()
        panel.close()
        panel.invalidateActivations()
        Log.app.notice("The session ended; every icon is back.")
    }

    /// A read, the watcher or a press found Accessibility access refused. End the
    /// session at once, then let a trust re-check decide whether to start again.
    private func accessRefused() {
        endSession()
        refusalsInARow += 1
        refusalCheck += 1
        let check = refusalCheck
        Log.app.notice("Access refused (\(self.refusalsInARow) in a row); checking the permission.")
        trust.verify { [weak self] trusted in
            guard let self else { return }
            guard check == refusalCheck, session == nil else {
                Log.app.notice("Permission check superseded (a newer check or a new session).")
                return
            }
            if trusted, refusalsInARow <= 2 {
                Log.app.notice("The permission reads granted; starting again.")
                startSession()
            } else {
                // Trust reads false, or keeps contradicting the refusals: wait for macOS
                // to report a change.
                Log.app.notice("The permission reads \(trusted ? "granted but keeps being refused" : "off"); asking for it.")
                startup.showAccessibilityOnboarding()
            }
        }
    }

    /// MenuBarAgent quit: show everything without a notice while the watcher waits for it
    /// to return; its re-attachment runs the self-check again.
    private func agentGone(in current: Int) {
        guard session == current else { return }
        agentAway = true
        quietSafeMode()
    }

    /// Show everything without the notice: the situation is expected to resolve itself.
    private func quietSafeMode() {
        if case .safeMode = model.phase {} else { model.enterSafeMode(.watcherUnavailable) }
        releaseForSafeMode()
        recovering = false
    }

    private func watcherUnavailable(in current: Int) {
        guard session == current else { return }
        agentAway = false
        enterSafeMode(.watcherUnavailable)
    }

    private func afterRead(retry: Bool = false) {
        switch model.phase {
        case .ready:
            wasReady = true
            notices.close()
            setUpHotkeyIfNeeded()
        case .safeMode(.selfCheckFailed(let failure)) where !recovering && (wasReady || failure == .beretItemMissing):
            // A read failed after beret had been ready (often the bar was mid-change), or
            // at launch before macOS listed beret's own item. Show everything now, check
            // once more shortly; say so only if it persists.
            releaseForSafeMode()
            recovering = true
            recoveryToken += 1
            let current = session
            let token = recoveryToken
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                guard let self, session == current, recovering, recoveryToken == token else { return }
                guard let attachment = watcher?.attachment else {
                    recovering = false
                    return
                }
                Task { await self.read(.selfCheck(attachment: attachment, retry: true)) }
            }
        case .safeMode(.selfCheckFailed) where recovering && !retry:
            // A change-driven check failed while the retry is pending: the bar is still
            // changing. Stay released and let the retry decide.
            releaseForSafeMode()
        case .safeMode:
            enterSafeMode(nil)
        default:
            break
        }
        if model.phase == .ready { recovering = false }
    }

    /// Show everything, close the panel, drop pending presses, say so once.
    private func enterSafeMode(_ reason: SafeModeReason?) {
        if let reason {
            if case .safeMode = model.phase {} else { model.enterSafeMode(reason) }
        }
        releaseForSafeMode()
        recovering = false
        // A MenuBarAgent restart is routine: the notice waits until it doesn't come back.
        guard !agentAway else { return }
        showSafeModeNoticeOnce()
    }

    private func releaseForSafeMode() {
        statusItems.setDividerLength(0)
        generation.bump()
        panel.close()
        panel.invalidateActivations()
    }

    /// Nothing is registered until the person confirms a shortcut (D3). Development
    /// builds keep settings in memory, so they ask once per launch.
    private func setUpHotkeyIfNeeded() {
        guard !hotkeySetupDone else { return }
        hotkeySetupDone = true
        if let combo = store.settings.hotkey, case .success = hotkey.register(combo) {
            menu.showHotkey(combo)
            return
        }
        startup.showHotkeySetup(hotkey: hotkey) { [weak self] combo in
            self?.store.settings.hotkey = combo
            self?.menu.showHotkey(combo)
        }
    }

    private func showSettings() {
        settingsWindow.show(hotkey: hotkey, store: store) { [weak self] combo in
            self?.store.settings.hotkey = combo
            self?.menu.showHotkey(combo)
        }
    }

    /// contracts/ui-surfaces.md, "Notices": once, calm, with a way to report it.
    private func showSafeModeNoticeOnce() {
        guard !safeModeNoticeShown else { return }
        safeModeNoticeShown = true
        notices.showSafeModeNotice()
    }
}
