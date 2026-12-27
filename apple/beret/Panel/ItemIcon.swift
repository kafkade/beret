import AppKit

/// An item's icon for the panel, without ever capturing the screen (FR-004, research
/// R10): an SF Symbol for Apple's known modules, otherwise the owning app's icon.
enum ItemIcon {
    static let appleSymbols: [String: String] = [
        "com.apple.menuextra.battery": "battery.100",
        "com.apple.menuextra.wifi": "wifi",
        "com.apple.menuextra.clock": "clock",
        "com.apple.menuextra.controlcenter": "switch.2",
        "com.apple.menuextra.user": "person.crop.circle",
        "com.apple.menuextra.focusmode": "moon",
        "com.apple.menuextra.sound": "speaker.wave.2",
        "com.apple.menuextra.display": "display",
        "com.apple.menuextra.bluetooth": "dot.radiowaves.left.and.right",
        "com.apple.menuextra.airdrop": "airplayaudio",
    ]

    @MainActor
    static func image(for item: ScannedItem) -> NSImage {
        if let identifier = item.axIdentifier, let symbol = appleSymbols[identifier],
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        {
            image.isTemplate = true
            return image
        }
        if let icon = NSRunningApplication(processIdentifier: item.pid)?.icon {
            return icon
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }

    /// The owning app's name, for the panel and VoiceOver.
    @MainActor
    static func appName(for item: ScannedItem) -> String {
        NSRunningApplication(processIdentifier: item.pid)?.localizedName ?? item.bundleID
    }
}
