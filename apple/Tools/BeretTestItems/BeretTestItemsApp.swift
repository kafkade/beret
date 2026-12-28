import AppKit
import os

// Development only: configurable status items for testing beret without touching
// other apps' items (quickstart.md, "Safety rules"). Never shipped.
//
//   open -n apps/BeretTestItems.app --args --items 3 [--named] [--ticking]
//
// --items N   how many items (default 3)
// --named     give every item an accessibility identifier (default: none, so beret
//             falls back to ordinal identities)
// --ticking   change the first item's title every second, like a clock
// --popover   the last item opens a popover instead of a menu
// --report P  also append each "menu opened" / "popover opened" line to file P (UI tests)
//
// Posting the distributed notification com.kafkade.beret.testitems.addItem adds one
// item: a layout change with no app launching or quitting (UI tests).
//
// Each menu or popover logs when it opens (subsystem com.kafkade.beret.testitems), so
// `log stream` shows how long a press from beret's panel took to open it.
//
// Each item's menu can add, remove, or reshuffle items while beret runs.

@main
@MainActor
enum BeretTestItemsMain {
    private static var controller: TestItemsController?

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        controller = TestItemsController(arguments: CommandLine.arguments)
        app.run()
    }
}

@MainActor
final class TestItemsController: NSObject, NSMenuDelegate {
    private static let log = Logger(subsystem: "com.kafkade.beret.testitems", category: "open")
    static let addItemNotification = Notification.Name("com.kafkade.beret.testitems.addItem")
    private var items: [NSStatusItem] = []
    private var nextNumber = 1
    private let named: Bool
    private let popoverLast: Bool
    private var ticker: Timer?
    private let report: URL?
    private let popover = NSPopover()

    init(arguments: [String]) {
        named = arguments.contains("--named")
        popoverLast = arguments.contains("--popover")
        report = arguments.firstIndex(of: "--report").flatMap { index in
            arguments.indices.contains(index + 1) ? URL(fileURLWithPath: arguments[index + 1]) : nil
        }
        super.init()
        let count = arguments.firstIndex(of: "--items").flatMap { index in
            arguments.indices.contains(index + 1) ? Int(arguments[index + 1]) : nil
        } ?? 3
        for _ in 0..<max(1, count) { addItem() }
        popover.behavior = .transient
        popover.contentViewController = NSViewController()
        popover.contentViewController?.view = NSTextField(labelWithString: "  beret test popover  ")
        if popoverLast, let last = items.last {
            last.menu = nil
            last.button?.target = self
            last.button?.action = #selector(togglePopover(_:))
        }
        DistributedNotificationCenter.default().addObserver(
            forName: Self.addItemNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.addItem() }
        }
        if arguments.contains("--ticking") {
            ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        }
    }

    @objc func addItem() {
        let number = nextNumber
        nextNumber += 1
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "test.item.\(number)"
        item.button?.title = "T\(number)"
        if named {
            item.button?.setAccessibilityIdentifier("com.kafkade.beret.testitems.\(number)")
        }
        item.menu = menu(for: number)
        items.append(item)
    }

    @objc func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            Self.log.notice("popover opened: \(sender.title, privacy: .public)")
            record("popover opened: \(sender.title)")
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        Self.log.notice("menu opened: \(menu.title, privacy: .public)")
        record("menu opened: \(menu.title)")
    }

    /// Appends a line to the `--report` file, for tests that can't read the log.
    private func record(_ line: String) {
        guard let report else { return }
        if !FileManager.default.fileExists(atPath: report.path) {
            FileManager.default.createFile(atPath: report.path, contents: nil)
        }
        guard let handle = try? FileHandle(forWritingTo: report) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data((line + "\n").utf8))
    }

    @objc func removeItem() {
        guard items.count > 1, let last = items.popLast() else { return }
        NSStatusBar.system.removeStatusItem(last)
    }

    /// Removes and re-adds every item, so their positions change while beret runs.
    @objc func reshuffle() {
        let count = items.count
        items.forEach { NSStatusBar.system.removeStatusItem($0) }
        items = []
        for _ in 0..<count { addItem() }
    }

    private func tick() {
        let seconds = Calendar.current.component(.second, from: Date())
        items.first?.button?.title = String(format: "T1 :%02d", seconds)
    }

    private func menu(for number: Int) -> NSMenu {
        let menu = NSMenu(title: "Test item \(number)")
        menu.delegate = self
        menu.addItem(NSMenuItem(title: "Test item \(number)", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        for (title, action) in [
            ("Add an item", #selector(addItem)), ("Remove the last item", #selector(removeItem)),
            ("Reshuffle items", #selector(reshuffle)),
        ] {
            let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
            entry.target = self
            menu.addItem(entry)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }
}
