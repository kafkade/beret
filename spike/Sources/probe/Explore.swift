import AppKit
import ApplicationServices

func exploreAgent() {
    guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { print("no agent"); return }
    let app = AXUIElementCreateApplication(agent.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 0.5)
    print("MenuBarAgent app attributes:")
    for a in axAttrNames(app) { print("  \(a) = \(describe(ax(app, a)))") }
    for w in (ax(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] { print("window:"); dumpTree(w, depth: 1, maxDepth: 3) }
    for c in axChildren(app) { print("child:"); dumpTree(c, depth: 1, maxDepth: 1) }
    let sys = AXUIElementCreateSystemWide()
    print("systemwide attrs:", axAttrNames(sys))
    // Hit-test the bar at a few x positions, including behind the notch.
    for x in stride(from: 0, through: 1720, by: 40) {
        var el: AXUIElement?
        if AXUIElementCopyElementAtPosition(sys, Float(x), 15, &el) == .success, let el {
            var pid: pid_t = 0; AXUIElementGetPid(el, &pid)
            let bid = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "?"
            print("hit x=\(x): pid=\(pid) \(bid) role=\(axString(el, kAXRoleAttribute) ?? "-") id=\(axString(el, kAXIdentifierAttribute) ?? "-") title=\(axString(el, kAXTitleAttribute) ?? "-") desc=\(axString(el, kAXDescriptionAttribute) ?? "-")")
        }
    }
}

func agentWindow() -> AXUIElement? {
    guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { return nil }
    let app = AXUIElementCreateApplication(agent.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 0.5)
    return (ax(app, kAXWindowsAttribute) as? [AXUIElement])?.first
}

func dumpAll(_ el: AXUIElement, _ pad: String) {
    var pid: pid_t = 0; AXUIElementGetPid(el, &pid)
    print("\(pad)pid=\(pid) actions=\(axActions(el))")
    for a in axAttrNames(el) { print("\(pad)  \(a)\(axSettable(el, a) ? "*" : "") = \(describe(ax(el, a)).prefix(160))") }
}

func agentDetail(match: String) {
    guard let w = agentWindow() else { return }
    if match == "sections" {
        for s in (ax(w, "AXSections") as? [[String: Any]]) ?? [] { print(s.mapValues { v -> String in String(describing: v).prefix(80).description }) }
        return
    }
    for g in axChildren(w) {
        let kids = axChildren(g)
        let text = ([g] + kids).map { "\(axString($0, kAXIdentifierAttribute) ?? "")|\(axString($0, kAXTitleAttribute) ?? "")|\(axString($0, kAXDescriptionAttribute) ?? "")|\(axString($0, kAXHelpAttribute) ?? "")" }.joined()
        if text.contains(match) {
            print("GROUP"); dumpAll(g, "  ")
            for k in kids { print("  CHILD"); dumpAll(k, "    ") }
        }
    }
}

/// Finds an item by AX identifier in MenuBarAgent's window. Returns (wrapper group, app-owned child).
func findAgentItem(_ ident: String) -> (AXUIElement, AXUIElement)? {
    guard let w = agentWindow() else { return nil }
    for g in axChildren(w) {
        for k in axChildren(g) where axString(k, kAXIdentifierAttribute) == ident { return (g, k) }
    }
    return nil
}

func press(_ ident: String, target: String, action: String) {
    guard let (g, k) = findAgentItem(ident) else { print("not found"); return }
    let el = target == "group" ? g : k
    AXUIElementSetMessagingTimeout(el, 3)
    let before = NSEvent.mouseLocation
    let t0 = Date().timeIntervalSince1970
    let err = AXUIElementPerformAction(el, action as CFString)
    let t1 = Date().timeIntervalSince1970
    print(String(format: "press %@ %@ %@ -> err=%d start=%.6f returned=+%.1fms cursorBefore=%@ cursorAfter=%@", ident, target, action, err.rawValue, t0, (t1 - t0) * 1000, "\(before)", "\(NSEvent.mouseLocation)"))
}

func findByIdentifier(_ root: AXUIElement, _ ident: String, depth: Int = 0) -> AXUIElement? {
    if axString(root, kAXIdentifierAttribute) == ident { return root }
    guard depth < 4 else { return nil }
    for c in axChildren(root) { if let f = findByIdentifier(c, ident, depth: depth + 1) { return f } }
    return nil
}

/// Presses any element (by AXIdentifier) found in MenuBarAgent's window or extras bar, without blocking the caller's thread.
func pressAny(_ ident: String, action: String) {
    guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { return }
    let roots = [agentWindow(), extrasBar(pid: agent.processIdentifier).0].compactMap { $0 }
    guard let el = roots.lazy.compactMap({ findByIdentifier($0, ident) }).first else { print("not found \(ident)"); return }
    AXUIElementSetMessagingTimeout(el, 5)
    let before = NSEvent.mouseLocation
    let t0 = Date().timeIntervalSince1970
    let err = AXUIElementPerformAction(el, action as CFString)
    let t1 = Date().timeIntervalSince1970
    print(String(format: "pressAny %@ %@ -> err=%d start=%.6f returned=+%.1fms cursorMoved=%@", ident, action, err.rawValue, t0, (t1 - t0) * 1000, before == NSEvent.mouseLocation ? "no" : "YES"))
}

/// Lists every top-level window of MenuBarAgent and its first levels.
func agentWindowsDump(depth: Int) {
    guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { return }
    let app = AXUIElementCreateApplication(agent.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 0.5)
    for w in (ax(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] { dumpTree(w, depth: 0, maxDepth: depth) }
}

func findByKey(_ root: AXUIElement, _ key: String, depth: Int = 0) -> AXUIElement? {
    if axString(root, kAXIdentifierAttribute) == key || axString(root, kAXTitleAttribute) == key { return root }
    guard depth < 4 else { return nil }
    for c in axChildren(root) { if let f = findByKey(c, key, depth: depth + 1) { return f } }
    return nil
}

func windowIDs() -> [Int: [String: Any]] {
    let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    var out: [Int: [String: Any]] = [:]
    for w in info { if let n = w[kCGWindowNumber as String] as? Int { out[n] = w } }
    return out
}

func openMenus() -> [AXUIElement] {
    // AXMenu elements currently open in any app that owns a status item (cheap check via system-wide focused app is unreliable).
    var menus: [AXUIElement] = []
    for app in NSWorkspace.shared.runningApplications {
        guard let bar = extrasBar(pid: app.processIdentifier).0 else { continue }
        for item in axChildren(bar) { menus += axChildren(item).filter { axString($0, kAXRoleAttribute) == kAXMenuRole } }
    }
    return menus
}

/// Performs an action on an item, measures time until a new on-screen window appears, waits, then closes it.
func activate(_ key: String, action: String, close: String) {
    guard let w = agentWindow(), let el = findByKey(w, key) else { print("not found \(key)"); return }
    var pid: pid_t = 0; AXUIElementGetPid(el, &pid)
    let before = windowIDs()
    let cursor = NSEvent.mouseLocation
    let t0 = Date().timeIntervalSince1970
    var actErr: AXError = .success
    var returnedAt = 0.0
    let done = DispatchSemaphore(value: 0)
    Thread.detachNewThread {
        AXUIElementSetMessagingTimeout(el, 6)
        actErr = AXUIElementPerformAction(el, action as CFString)
        returnedAt = Date().timeIntervalSince1970
        done.signal()
    }
    var newWin: [String: Any]? = nil, appearedAt = 0.0
    while Date().timeIntervalSince1970 - t0 < 1.5 {
        let now = windowIDs()
        if let n = now.keys.first(where: { before[$0] == nil }) { newWin = now[n]; appearedAt = Date().timeIntervalSince1970; break }
        usleep(2000)
    }
    let b = newWin?[kCGWindowBounds as String] as? [String: Any] ?? [:]
    print(String(format: "activate %@ %@ pid=%d: newWindow=%@ owner=%@ layer=%@ bounds=%@,%@ %@x%@ after %.1f ms; cursorMoved=%@",
                 key, action, pid, newWin == nil ? "none" : "yes", "\(newWin?[kCGWindowOwnerName as String] ?? "-")", "\(newWin?[kCGWindowLayer as String] ?? "-")",
                 "\(b["X"] ?? "-")", "\(b["Y"] ?? "-")", "\(b["Width"] ?? "-")", "\(b["Height"] ?? "-")", (appearedAt - t0) * 1000, cursor == NSEvent.mouseLocation ? "no" : "YES"))
    Thread.sleep(forTimeInterval: 1.5)
    if close == "esc" {
        // Escape goes only to the process that owns the new window, never to the frontmost app.
        if let owner = newWin?[kCGWindowOwnerPID as String] as? pid_t {
            let src = CGEventSource(stateID: .hidSystemState)
            for down in [true, false] { CGEvent(keyboardEventSource: src, virtualKey: 53, keyDown: down)?.postToPid(owner); usleep(20000) }
            print("  Escape posted to pid \(owner)")
        }
    } else if close == "toggle" {
        print("  toggle press -> \(AXUIElementPerformAction(el, kAXPressAction as CFString).rawValue)")
    } else {
        // Menus opened from a status button appear as AXMenu children of that button.
        let menus = axChildren(el).filter { axString($0, kAXRoleAttribute) == kAXMenuRole }
        for m in menus { print("  AXCancel on menu -> \(AXUIElementPerformAction(m, kAXCancelAction as CFString).rawValue)") }
        if menus.isEmpty { print("  no AXMenu child found") }
    }
    let r = done.wait(timeout: .now() + 3)
    print(String(format: "  first call returned err=%d after %.0f ms (%@)", actErr.rawValue, returnedAt > 0 ? (returnedAt - t0) * 1000 : -1, r == .success ? "done" : "still blocked"))
    Thread.sleep(forTimeInterval: 0.6)
    let leftover = windowIDs().keys.filter { before[$0] == nil }
    print("  windows still open after close: \(leftover.count)")
}
