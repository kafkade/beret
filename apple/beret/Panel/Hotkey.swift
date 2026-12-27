import AppKit
import Carbon.HIToolbox

/// A global shortcut: a virtual key code and modifiers (data-model.md `Settings.hotkey`).
struct KeyCombo: Equatable, Sendable {
    var keyCode: UInt32
    var modifiers: NSEvent.ModifierFlags.RawValue
    /// What to show, captured when the combo was recorded ("B").
    var key: String

    /// The suggestion confirmed during setup (D3). ⌃⌘B avoids VoiceOver's ⌃⌥ keys.
    static let suggested = KeyCombo(
        keyCode: UInt32(kVK_ANSI_B), modifiers: NSEvent.ModifierFlags([.control, .command]).rawValue, key: "B")

    var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

    var display: String {
        var symbols = ""
        if flags.contains(.control) { symbols += "⌃" }
        if flags.contains(.option) { symbols += "⌥" }
        if flags.contains(.shift) { symbols += "⇧" }
        if flags.contains(.command) { symbols += "⌘" }
        return symbols + key
    }

    /// Needs at least one of ⌘, ⌃ or ⌥, so plain typing can't trigger it.
    var isAcceptable: Bool {
        !flags.intersection([.command, .control, .option]).isEmpty
    }

    var carbonModifiers: UInt32 {
        var value: UInt32 = 0
        if flags.contains(.command) { value |= UInt32(cmdKey) }
        if flags.contains(.option) { value |= UInt32(optionKey) }
        if flags.contains(.control) { value |= UInt32(controlKey) }
        if flags.contains(.shift) { value |= UInt32(shiftKey) }
        return value
    }
}

enum HotkeyError: Error, Equatable {
    /// Another app already uses this shortcut.
    case taken
    case notAcceptable
    case failed(OSStatus)
}

/// beret's one global hotkey, through Carbon's `RegisterEventHotKey` (research R11): it
/// needs no Input Monitoring and consumes the keystroke.
@MainActor
final class Hotkey {
    private static let signature: OSType = 0x4252_4554  // "BRET"
    private static let identifier: UInt32 = 1
    fileprivate static weak var active: Hotkey?

    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private(set) var combo: KeyCombo?
    var onPress: (@MainActor () -> Void)?

    /// Registers `combo`. The new combo is registered before the old one is released, so
    /// a failed change keeps the shortcut that worked.
    func register(_ combo: KeyCombo) -> Result<Void, HotkeyError> {
        guard combo.isAcceptable else { return .failure(.notAcceptable) }
        if combo == self.combo, hotKey != nil { return .success(()) }
        if case .failure(let error) = installHandlerIfNeeded() { return .failure(error) }
        var reference: EventHotKeyRef?
        // Exclusive: a shortcut another app holds is reported as taken instead of being
        // registered and then never delivered.
        let status = RegisterEventHotKey(
            combo.keyCode, combo.carbonModifiers,
            EventHotKeyID(signature: Self.signature, id: Self.identifier),
            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &reference)
        guard status == noErr, let reference else {
            return .failure(status == OSStatus(eventHotKeyExistsErr) ? .taken : .failed(status))
        }
        if let old = hotKey { UnregisterEventHotKey(old) }
        hotKey = reference
        self.combo = combo
        return .success(())
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        combo = nil
        if let handler { RemoveEventHandler(handler) }
        handler = nil
        if Self.active === self { Self.active = nil }
    }

    private func installHandlerIfNeeded() -> Result<Void, HotkeyError> {
        guard handler == nil else { return .success(()) }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), hotkeyHandler, 1, &spec, nil, &handler)
        guard status == noErr else {
            handler = nil
            return .failure(.failed(status))
        }
        Self.active = self
        return .success(())
    }

    /// Whether the event was beret's hotkey.
    fileprivate static func pressed(_ id: EventHotKeyID) -> Bool {
        guard id.signature == signature, id.id == identifier, let active else { return false }
        active.onPress?()
        return true
    }
}

/// Noncapturing C handler. Carbon delivers application-target events on the main thread.
private func hotkeyHandler(
    _ next: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    var id = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
        MemoryLayout<EventHotKeyID>.size, nil, &id)
    guard status == noErr else { return status }
    let handled = MainActor.assumeIsolated { Hotkey.pressed(id) }
    return handled ? noErr : OSStatus(eventNotHandledErr)
}
