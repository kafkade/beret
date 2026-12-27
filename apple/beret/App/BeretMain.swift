import AppKit

/// beret runs as an agent: no Dock icon, no main window, just its menu bar items.
@main
@MainActor
enum BeretMain {
    private static var delegate: AppDelegate?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        Self.delegate = delegate
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
