import AppKit
import ApplicationServices
import SwiftUI

/// First run without the Accessibility permission (FR-001, FR-002, US1 scenario 1).
/// Nothing in the menu bar changes until access is granted; then beret continues
/// without a relaunch.
struct AccessibilityOnboardingView: View {
    var openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("beret needs Accessibility access")
                .font(.title2.weight(.semibold))
            Text(
                "beret uses Accessibility to find the icons in your menu bar and open them for you, so nothing is ever out of reach."
            )
            Text(
                "It never asks for Screen Recording and never reads what's in your windows. Until you allow it, beret changes nothing in your menu bar."
            )
            .foregroundStyle(.secondary)
            Text("Turn on beret in Privacy & Security. beret continues by itself once it's on.")
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Open Accessibility Settings", action: openSettings)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 440)
    }
}

/// Small windows beret shows: onboarding, the hotkey setup and the safe-mode notice.
@MainActor
final class StartupWindows {
    private var window: NSWindow?

    func showAccessibilityOnboarding() {
        show(title: "Welcome to beret", content: AccessibilityOnboardingView { Self.openSettings() })
        // Asking once registers beret, so it's listed in Settings. macOS shows its own
        // prompt unless the request was dismissed recently; then it stays silent.
        Self.requestAccess()
    }

    func showHotkeySetup(hotkey: Hotkey, done: @escaping @MainActor (KeyCombo?) -> Void) {
        show(
            title: "beret's shortcut",
            content: HotkeySetupView(hotkey: hotkey) { [weak self] combo in
                self?.close()
                done(combo)
            })
    }

    func showSafeModeNotice() {
        show(
            title: "beret",
            content: SafeModeNoticeView(
                report: { [weak self] in
                    self?.close()
                    if let url = URL(string: "https://github.com/kafkade/beret/issues/new?template=bug.yml") {
                        NSWorkspace.shared.open(url)
                    }
                },
                dismiss: { [weak self] in self?.close() }))
    }

    func close() {
        window?.close()
        window = nil
    }

    static func requestAccess() {
        let prompt = ["AXTrustedCheckOptionPrompt": true] as CFDictionary  // kAXTrustedCheckOptionPrompt
        _ = AXIsProcessTrustedWithOptions(prompt)
    }

    /// The button always works: it opens the pane where beret is switched on. On macOS
    /// 27.3 that anchor opens System & App Protection Override (spike #31).
    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func show(title: String, content: some View) {
        close()
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
