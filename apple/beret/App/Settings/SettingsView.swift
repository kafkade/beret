import AppKit
import SwiftUI

/// beret's settings (contracts/ui-surfaces.md, "Settings"): the hotkey and the
/// secondary-click opt-in. Launch at login joins with US4.
struct SettingsView: View {
    let hotkey: Hotkey
    let store: LayoutStore
    var hotkeyChanged: (KeyCombo?) -> Void
    @State private var recorder = HotkeyRecorder()
    @State private var problem: String?
    @State private var current: KeyCombo?
    @State private var optIn = false

    var body: some View {
        Form {
            LabeledContent("Open the panel") {
                HStack {
                    Text(recorder.isRecording ? "Press a shortcut…" : (current?.display ?? "None"))
                        .monospaced()
                    Button(recorder.isRecording ? "Cancel" : "Change…") {
                        recorder.isRecording ? recorder.stop() : recorder.start()
                    }
                    if current != nil, !recorder.isRecording {
                        Button("Remove") { remove() }
                    }
                }
            }
            if let message = problem ?? recorder.problem {
                Text(message).foregroundStyle(.red)
            }
            Toggle(isOn: $optIn) {
                Text("Allow beret to right-click other apps’ icons")
                Text(
                    "Some apps only open their right-click menu for a real click. beret would move the pointer briefly to do it, then put it back."
                )
            }
            .onChange(of: optIn) { _, value in store.settings.secondaryClickOptIn = value }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .onAppear {
            current = store.settings.hotkey
            optIn = store.settings.secondaryClickOptIn
            recorder.onRecord = { change(to: $0) }
        }
        .onDisappear { recorder.stop() }
    }

    private func change(to combo: KeyCombo) {
        switch hotkey.register(combo) {
        case .success:
            problem = nil
            current = combo
            hotkeyChanged(combo)
        case .failure(.taken): problem = "\(combo.display) is already used by another app. Choose another."
        case .failure: problem = "\(combo.display) can't be used. Choose another."
        }
    }

    private func remove() {
        hotkey.unregister()
        current = nil
        hotkeyChanged(nil)
    }
}

@MainActor
final class SettingsWindow {
    private var window: NSWindow?

    func show(hotkey: Hotkey, store: LayoutStore, hotkeyChanged: @escaping (KeyCombo?) -> Void) {
        if window == nil {
            let host = NSHostingController(
                rootView: SettingsView(hotkey: hotkey, store: store, hotkeyChanged: hotkeyChanged))
            let window = NSWindow(contentViewController: host)
            window.title = "beret Settings"
            window.styleMask = [.titled, .closable]
            // A grouped Form scrolls, so it has no height of its own: without this the
            // window opens as a bare title bar.
            window.setContentSize(host.view.fittingSize)
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
