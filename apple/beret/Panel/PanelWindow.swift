import AppKit
import Observation

/// What the panel shows right now.
@MainActor
@Observable
final class PanelState {
    var entries: [PanelEntry] = []
    var selection = 0
    /// A short note shown in the panel ("…needs the right-click setting").
    var message: String?
    /// Counts openings, so VoiceOver's focus moves to the selection on each one.
    var opened = 0

    var selected: PanelEntry? {
        entries.indices.contains(selection) ? entries[selection] : nil
    }

    func move(by offset: Int) {
        guard !entries.isEmpty else { return }
        selection = (selection + offset + entries.count) % entries.count
        message = nil
    }
}

/// The panel beneath the notch (contracts/ui-surfaces.md, "The panel"). Non-activating:
/// it takes the keyboard without bringing beret forward, so the app in front stays in
/// front and an item's menu opens for its own app (research R10).
final class PanelWindow: NSPanel {
    /// Keys the panel handles itself, before SwiftUI sees them.
    var onKey: ((NSEvent) -> Bool)?

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 120),
            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        level = .popUpMenu
        isFloatingPanel = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        setAccessibilityLabel("beret")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, onKey?(event) == true { return }
        super.sendEvent(event)
    }

    /// Where the panel goes: centred beneath the notch, or under the menu bar's right
    /// side on a display without one; always inside that screen.
    nonisolated static func frame(size: CGSize, on geometry: DisplayGeometry) -> CGRect {
        let gap: CGFloat = 6
        let screen = geometry.screenFrame
        let size = CGSize(
            width: min(size.width, screen.width - 2 * gap),
            height: min(size.height, geometry.menuBarRect.minY - screen.minY - 2 * gap))
        let centreX = geometry.notchRect?.midX ?? (geometry.menuBarRect.maxX - size.width / 2 - 12)
        var frame = CGRect(
            x: centreX - size.width / 2, y: geometry.menuBarRect.minY - gap - size.height,
            width: size.width, height: size.height)
        frame.origin.x = min(max(frame.minX, screen.minX + gap), screen.maxX - gap - frame.width)
        frame.origin.y = max(frame.minY, screen.minY + gap)
        return frame
    }
}
