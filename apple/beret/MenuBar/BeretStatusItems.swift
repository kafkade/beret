import AppKit

/// beret's own two status items: its icon, which opens the panel, and the divider
/// that hides everything to its left (research R6). macOS removes both when beret
/// exits, which gives every hidden icon back. Stable autosave names keep their
/// positions across relaunches.
@MainActor
final class BeretStatusItems {
    nonisolated static let itemIdentifier = BeretItemIdentifiers.item
    nonisolated static let dividerIdentifier = BeretItemIdentifiers.divider

    let item: NSStatusItem
    let divider: NSStatusItem

    init() {
        // Created first, so macOS places the divider to its left.
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "beret.item"
        if let button = item.button {
            // Placeholder until the menu bar symbol is designed (#3).
            button.image = NSImage(systemSymbolName: "hat.widebrim", accessibilityDescription: "beret")
                ?? NSImage(systemSymbolName: "ellipsis.circle", accessibilityDescription: "beret")
            button.image?.isTemplate = true
            button.setAccessibilityIdentifier(Self.itemIdentifier)
        }

        divider = NSStatusBar.system.statusItem(withLength: 0)
        divider.autosaveName = "beret.divider"
        divider.button?.setAccessibilityIdentifier(Self.dividerIdentifier)
        divider.button?.setAccessibilityLabel("beret divider")
    }

    /// Sets how far the divider pushes items into macOS's overflow. `0` releases all.
    func setDividerLength(_ points: CGFloat) {
        divider.length = max(0, points)
    }
}
