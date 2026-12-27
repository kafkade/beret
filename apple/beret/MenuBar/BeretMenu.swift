import AppKit

/// beret's own item: a click opens the panel; a right-click or Control-click shows its
/// menu (contracts/ui-surfaces.md, "beret's menu bar item").
@MainActor
final class BeretMenu: NSObject {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let openPanelItem: NSMenuItem
    var onOpenPanel: (@MainActor () -> Void)?
    var onSettings: (@MainActor () -> Void)?

    init(statusItem: NSStatusItem) {
        self.statusItem = statusItem
        openPanelItem = NSMenuItem(title: "Open Panel", action: #selector(openPanel), keyEquivalent: "")
        super.init()
        openPanelItem.target = self
        menu.addItem(openPanelItem)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        let about = NSMenuItem(title: "About beret", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit beret", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.button?.target = self
        statusItem.button?.action = #selector(clicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    /// Shows the hotkey next to "Open Panel" in the menu.
    func showHotkey(_ combo: KeyCombo?) {
        openPanelItem.title = combo.map { "Open Panel (\($0.display))" } ?? "Open Panel"
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        let secondary = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        if secondary, let button = statusItem.button {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 4), in: button)
        } else {
            onOpenPanel?()
        }
    }

    @objc private func openPanel() { onOpenPanel?() }
    @objc private func showSettings() { onSettings?() }

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [.applicationName: "beret", .credits: NSAttributedString(string: "by kafkade")])
    }
}
