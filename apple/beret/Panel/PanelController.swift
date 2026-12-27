import AppKit
import Carbon.HIToolbox
import os
import SwiftUI

/// Opens and closes the panel and hands activations to the item controller (US1).
@MainActor
final class PanelController {
    private let window = PanelWindow()
    private let state = PanelState()
    private let model: MenuBarModel
    private let controller: any ItemController
    private let generation: TrustGeneration
    private let settings: () -> BeretSettings
    private var outsideClicks: Any?
    private var clicksInBeret: Any?
    private var activationInFlight = false
    /// Each press's token; a result for an older press is ignored.
    private var activationToken = 0
    private var openSignpost: OSSignpostIntervalState?

    /// Called when a press finds Accessibility access refused.
    var onAccessibilityLost: (@MainActor () -> Void)?
    /// beret's own status item window: a click there toggles the panel itself.
    var isStatusItemWindow: (@MainActor (NSWindow?) -> Bool)?
    /// Re-reads the bar through the app's one refresh path, with its fail-safe handling.
    var refreshBar: (@MainActor () async -> Void)?
    /// Bumped whenever the panel opens or presses are invalidated: a pending reopen from
    /// an older interaction is dropped.
    private var interaction = 0

    init(
        model: MenuBarModel, controller: any ItemController, generation: TrustGeneration,
        settings: @escaping () -> BeretSettings
    ) {
        self.model = model
        self.controller = controller
        self.generation = generation
        self.settings = settings
        window.contentView = NSHostingView(
            rootView: PanelView(state: state) { [weak self] entry, secondary in
                self?.activate(entry, secondary: secondary)
            })
        window.onKey = { [weak self] event in self?.handleKey(event) ?? false }
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    var isOpen: Bool { window.isVisible }

    func toggle() {
        isOpen ? close() : open()
    }

    /// Opens on the display with the pointer. Only when beret is ready: never in safe
    /// mode, never without Accessibility access.
    func open() {
        guard model.phase == .ready, let screen = NotchGeometry.screenWithPointer() else {
            NSSound.beep()
            return
        }
        interaction += 1
        openSignpost = Log.signposter.beginInterval("panel.open")
        state.entries = PanelModel.entries(from: model.items, appName: ItemIcon.appName(for:))
        state.selection = 0
        state.message = nil
        let rows = max(state.entries.count, 1)
        let geometry = NotchGeometry.geometry(of: screen)
        let maxHeight = geometry.screenFrame.height * 0.6
        let height = min(CGFloat(rows) * (PanelView.rowHeight + 2) + 16, maxHeight)
        window.setFrame(PanelWindow.frame(size: CGSize(width: PanelView.width, height: height), on: geometry), display: false)
        window.orderFrontRegardless()
        window.makeKey()
        // Clicks in other apps, and in beret's other windows, close the panel.
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        clicksInBeret = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, event.window !== self.window, self.isStatusItemWindow?(event.window) != true else {
                    return
                }
                self.close()
            }
            return event
        }
        if let openSignpost { Log.signposter.endInterval("panel.open", openSignpost) }
        openSignpost = nil
    }

    func close() {
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        if let clicksInBeret { NSEvent.removeMonitor(clicksInBeret) }
        clicksInBeret = nil
        guard window.isVisible else { return }
        window.orderOut(nil)
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_Escape:
            close()
        case kVK_UpArrow, kVK_LeftArrow:
            state.move(by: -1)
        case kVK_DownArrow, kVK_RightArrow:
            state.move(by: 1)
        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Space:
            if let entry = state.selected {
                activate(entry, secondary: event.modifierFlags.contains(.option))
            }
        default:
            return false
        }
        return true
    }

    /// Closes the panel, then opens the item's menu. The pointer never moves.
    private func activate(_ entry: PanelEntry, secondary: Bool) {
        guard model.phase == .ready, !activationInFlight else { return }
        let optIn = settings().secondaryClickOptIn
        if secondary, entry.secondaryNeedsOptIn, !optIn {
            state.message = "Its right-click menu needs “Allow beret to right-click other apps’ icons” in Settings."
            return
        }
        let request = ActivationRequest(
            identity: entry.identity, appItemCount: entry.appItemCount, axIdentifier: entry.item.axIdentifier,
            pid: entry.item.pid, token: entry.item.token, secondary: secondary, secondaryClickOptIn: optIn, generation: generation.current)
        // From the choice to the AX call returning; the item's menu opening is measured in
        // the test app's log (quickstart Scenario 2).
        let signpost = Log.signposter.beginInterval("item.activate")
        Log.menuBar.notice("Item chosen in the panel.")
        // Any later open, or lost access, supersedes this choice's follow-up.
        let chosen = interaction
        close()
        activationInFlight = true
        activationToken += 1
        let token = activationToken
        let controller = controller
        Task {
            let result: Result<ActivationOutcome, ActivationError>
            do throws(ActivationError) {
                result = .success(try await controller.activate(request))
            } catch {
                result = .failure(error)
            }
            Log.signposter.endInterval("item.activate", signpost)
            guard token == activationToken else { return }
            activationInFlight = false
            // A result from an earlier session (access lost, safe mode) changes nothing.
            guard request.generation == generation.current else { return }
            finish(result, chosen: chosen)
        }
    }

    /// Forgets any press in flight: its result will be ignored.
    func invalidateActivations() {
        activationToken += 1
        interaction += 1
        activationInFlight = false
    }

    private func finish(_ result: Result<ActivationOutcome, ActivationError>, chosen: Int) {
        switch result {
        case .success(.opened):
            break
        case .success(.uncertain):
            Log.menuBar.notice("An item's app didn't answer in time; its menu may still open.")
        case .failure(.barChanged), .failure(.notFound):
            // Read the bar again first, so the panel offers what's there now; reopen only if
            // nothing newer happened meanwhile (another open, access lost, safe mode).
            let session = generation.current
            Task { [weak self] in
                guard let self, chosen == interaction else { return }
                await refreshBar?()
                guard chosen == interaction, session == generation.current, !isOpen else { return }
                open()
                state.message = "The menu bar changed. Choose the item again."
            }
        case .failure(.simulatedClickUnavailable):
            guard chosen == interaction, !isOpen else { return }
            open()
            state.message = "Right-clicking other apps’ icons arrives in a later build."
        case .failure(.needsSecondaryClickOptIn):
            guard chosen == interaction, !isOpen else { return }
            open()
            state.message = "Its right-click menu needs “Allow beret to right-click other apps’ icons” in Settings."
        case .failure(.accessibilityLost):
            onAccessibilityLost?()
        case .failure(.stale):
            break
        case .failure(let error):
            Log.menuBar.error("An item couldn't be opened: \(String(describing: error), privacy: .public)")
            NSSound.beep()
        }
    }
}
