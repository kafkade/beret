import AppKit
import SwiftUI

/// Records a shortcut: listens to key presses only while recording, and stops on a
/// valid combo, Esc, or when the view goes away.
@MainActor
@Observable
final class HotkeyRecorder {
    private(set) var isRecording = false
    private var monitor: Any?
    var onRecord: ((KeyCombo) -> Void)?
    var problem: String?

    func start() {
        stop()
        problem = nil
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
    }

    private func handle(_ event: NSEvent) {
        if event.keyCode == 53 {  // Esc
            stop()
            return
        }
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let key = (event.charactersIgnoringModifiers ?? "").uppercased()
        let combo = KeyCombo(keyCode: UInt32(event.keyCode), modifiers: flags.rawValue, key: key.isEmpty ? "?" : key)
        guard combo.isAcceptable else {
            problem = "Use ⌘, ⌃ or ⌥ with a key."
            return
        }
        stop()
        onRecord?(combo)
    }
}

/// Confirms beret's shortcut during setup (D3): the suggestion, another one, or none
/// (beret's icon in the menu bar always opens the panel).
struct HotkeySetupView: View {
    let hotkey: Hotkey
    var done: (KeyCombo?) -> Void
    @State private var recorder = HotkeyRecorder()
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Open beret's panel with a shortcut")
                .font(.title2.weight(.semibold))
            Text("The panel lists every menu bar icon that's out of reach. Clicking beret's icon opens it too.")
                .foregroundStyle(.secondary)
            if recorder.isRecording {
                Text("Press the new shortcut… (Esc to cancel)")
            }
            if let message = problem ?? recorder.problem {
                Text(message).foregroundStyle(.red)
            }
            HStack {
                Button("No shortcut") { done(nil) }
                Spacer()
                Button(recorder.isRecording ? "Cancel" : "Choose another…") {
                    recorder.isRecording ? recorder.stop() : recorder.start()
                }
                Button("Use \(KeyCombo.suggested.display)") { use(.suggested) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 460)
        .onAppear { recorder.onRecord = { use($0) } }
        .onDisappear { recorder.stop() }
    }

    private func use(_ combo: KeyCombo) {
        switch hotkey.register(combo) {
        case .success: done(combo)
        case .failure(.taken): problem = "\(combo.display) is already used by another app. Choose another."
        case .failure: problem = "\(combo.display) can't be used. Choose another."
        }
    }
}
