import AppKit

// Test-only status item host. Role comes from the bundle id suffix (multi, single, manager).
let bundleID = Bundle.main.bundleIdentifier ?? "dev.kafkade.beret.spike.unbundled"
let role = bundleID.components(separatedBy: ".").last ?? "single"
let autoClose = 1.5
let logDir = ProcessInfo.processInfo.environment["BERET_SPIKE_LOG"] ?? (FileManager.default.currentDirectoryPath + "/logs")

func log(_ s: String) {
    let line = String(format: "%.6f %@ %@\n", Date().timeIntervalSince1970, role, s)
    let url = URL(fileURLWithPath: logDir).appendingPathComponent("helper-\(role).log")
    try? FileManager.default.createDirectory(atPath: logDir, withIntermediateDirectories: true)
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
    else { try? line.write(to: url, atomically: false, encoding: .utf8) }
}

final class Controller: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var items: [NSStatusItem] = []
    var popover = NSPopover()
    var tick = 0

    func makeMenu(_ tag: String) -> NSMenu {
        let m = NSMenu(title: tag)
        m.delegate = self
        m.addItem(withTitle: "\(tag): test item", action: nil, keyEquivalent: "")
        m.addItem(withTitle: "Quit \(role)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        m.identifier = NSUserInterfaceItemIdentifier(tag)
        return m
    }

    func add(_ autosave: String, title: String, symbol: String?) -> NSStatusItem {
        let it = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        it.autosaveName = autosave
        it.behavior = [.removalAllowed]
        if let symbol, let img = NSImage(systemSymbolName: symbol, accessibilityDescription: title) { it.button?.image = img }
        it.button?.title = title
        it.button?.setAccessibilityIdentifier("beret-spike.\(autosave)")
        items.append(it)
        return it
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        switch role {
        case "multi":
            add("multiA", title: "MA", symbol: "a.circle").menu = makeMenu("multiA")
            let b = add("multiB", title: "MB", symbol: "b.circle")
            b.button?.target = self; b.button?.action = #selector(clicked(_:))
            b.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
            add("multiC", title: "MC 0", symbol: "c.circle").menu = makeMenu("multiC")
            Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.tick += 1
                self.items[2].button?.title = "MC \(self.tick)"
            }
        case "manager":
            // Spacer the external manager would own; starts collapsed.
            let s = add("spacer", title: "|", symbol: nil)
            s.length = NSStatusItem.variableLength
            s.menu = makeMenu("spacer")
        default:
            add("single", title: "S1", symbol: "s.circle").menu = makeMenu("single")
        }
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(command(_:)), name: .init("dev.kafkade.beret.spike.cmd"), object: bundleID)
        log("launched pid=\(getpid()) items=\(items.count) positions=\(defaultsPositions())")
    }

    func defaultsPositions() -> String {
        UserDefaults.standard.dictionaryRepresentation().filter { $0.key.hasPrefix("NSStatusItem") }.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ", ")
    }

    @objc func clicked(_ sender: NSStatusBarButton) {
        let ev = NSApp.currentEvent
        log("action item=multiB event=\(ev?.type.rawValue ?? 0) loc=\(NSEvent.mouseLocation)")
        if ev?.type == .rightMouseUp {
            let m = makeMenu("multiB-context")
            items[1].menu = m
            items[1].button?.performClick(nil)
            items[1].menu = nil
        } else {
            popover.contentViewController = NSViewController()
            popover.contentViewController!.view = NSTextField(labelWithString: "beret spike popover")
            popover.behavior = .transient
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            log("popover shown cursor=\(NSEvent.mouseLocation)")
            DispatchQueue.main.asyncAfter(deadline: .now() + autoClose) { [weak self] in self?.popover.close() }
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        log("menuWillOpen \(menu.identifier?.rawValue ?? menu.title) cursor=\(NSEvent.mouseLocation)")
        // Auto-dismiss so experiments never leave a menu open on the owner's screen.
        let t = Timer(timeInterval: autoClose, repeats: false) { _ in menu.cancelTracking() }
        RunLoop.current.add(t, forMode: .common)
    }
    func menuDidClose(_ menu: NSMenu) { log("menuDidClose \(menu.identifier?.rawValue ?? menu.title)") }

    @objc func command(_ n: Notification) {
        let u = n.userInfo as? [String: Any] ?? [:]
        let cmd = u["cmd"] as? String ?? ""
        let i = u["item"] as? Int ?? 0
        log("cmd \(u)")
        switch cmd {
        case "visible": items[i].isVisible = (u["value"] as? Int ?? 1) != 0
        case "length": items[i].length = CGFloat(u["value"] as? Double ?? -1)
        case "closeMenus": NSApp.windows.forEach { _ in }; items.forEach { $0.menu?.cancelTracking() }; popover.close()
        case "quit": NSApp.terminate(nil)
        case "report":
            for (k, it) in items.enumerated() {
                let f = it.button?.window?.frame ?? .zero
                log("report item=\(k) autosave=\(it.autosaveName ?? "-") visible=\(it.isVisible) length=\(it.length) windowFrame=\(f) win=\(it.button?.window?.windowNumber ?? -1) occl=\(it.button?.window?.occlusionState.rawValue ?? 0)")
            }
            log("defaults \(defaultsPositions())")
        default: break
        }
    }
}

let app = NSApplication.shared
let c = Controller()
app.delegate = c
app.setActivationPolicy(.accessory)
app.run()
