import AppKit
import ApplicationServices

/// A top-level slot in MenuBarAgent's window, named by the first identifier/title/help found inside it.
struct Slot { let group: AXUIElement; let item: AXUIElement; let key: String; let frame: CGRect; let pid: pid_t }

func slotKey(_ el: AXUIElement, depth: Int = 0) -> (String, AXUIElement)? {
    for a in [kAXIdentifierAttribute, kAXTitleAttribute, kAXHelpAttribute] {
        if let s = axString(el, a), !s.isEmpty { return (s, el) }
    }
    guard depth < 3 else { return nil }
    for c in axChildren(el) { if let r = slotKey(c, depth: depth + 1) { return r } }
    return nil
}

func slots() -> [Slot] {
    guard let w = agentWindow() else { return [] }
    return axChildren(w).compactMap { g in
        guard let p = axPoint(g), let s = axSize(g) else { return nil }
        let kid = axChildren(g).first ?? g
        let (key, item) = slotKey(g) ?? (NSRunningApplication(processIdentifier: axPid(kid))?.bundleIdentifier ?? "?", kid)
        return Slot(group: g, item: item, key: key, frame: CGRect(origin: p, size: s), pid: axPid(kid))
    }.sorted { $0.frame.minX < $1.frame.minX }
}

func overflowExpanded() -> Bool { slots().contains { $0.key == "menu-bar-overflow-indicator-expanded" } }

func setOverflow(expanded: Bool) {
    if overflowExpanded() == expanded { return }
    let key = expanded ? "menu-bar-overflow-indicator" : "menu-bar-overflow-indicator-expanded"
    if let s = slots().first(where: { $0.key == key }) { AXUIElementPerformAction(s.item, kAXPressAction as CFString) }
    usleep(700_000)
}

let allowedOwners: Set<String> = ["com.apple.MenuBarAgent", "com.apple.systemuiserver", "com.apple.controlcenter"]

func releaseInput(_ es: CGEventSource?, at: CGPoint) {
    if CGEventSource.buttonState(.combinedSessionState, button: .left) {
        CGEvent(mouseEventSource: es, mouseType: .leftMouseUp, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap)
    }
    if let f = CGEvent(source: es) { f.type = .flagsChanged; f.flags = []; f.post(tap: .cghidEventTap) }
}

/// Moves slot `src` to the left or right half of slot `dst` with a Cmd-drag (overflow expanded during the drag).
func move(_ src: String, side: String, of dst: String, allowApple: Bool, allowOwner: String? = nil) -> Bool {
    setOverflow(expanded: true)
    let all = slots()
    guard let s = all.first(where: { $0.key == src }), let d = all.first(where: { $0.key == dst }) else {
        print("missing slot src=\(src) dst=\(dst)"); setOverflow(expanded: false); return false
    }
    let owner = NSRunningApplication(processIdentifier: s.pid)?.bundleIdentifier ?? ""
    guard owner.hasPrefix("dev.kafkade.beret.spike.") || (allowApple && allowedOwners.contains(owner)) || owner == allowOwner else {
        print("REFUSED: \(src) owned by \(owner)"); setOverflow(expanded: false); return false
    }
    let from = CGPoint(x: s.frame.midX, y: 16)
    // Safety: the point we press must hit the intended item, not a neighbour that overlaps it.
    var hit: AXUIElement?
    AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(from.x), Float(from.y), &hit)
    let hitPid = hit.map(axPid) ?? -1
    let hitKey = hit.flatMap { slotKey($0)?.0 } ?? ""
    if hitPid != s.pid || (hitKey != "" && hitKey != src && !src.hasPrefix("com.") ) {
        print("ABORT: point \(from) hits pid \(hitPid) '\(hitKey)', not \(src)"); setOverflow(expanded: false); return false
    }
    let to = CGPoint(x: side == "left" ? d.frame.minX + d.frame.width * 0.25 : d.frame.minX + d.frame.width * 0.75, y: 16)
    let es = CGEventSource(stateID: .hidSystemState)
    let saved = CGEvent(source: nil)?.location ?? .zero
    func post(_ t: CGEventType, _ p: CGPoint) {
        let e = CGEvent(mouseEventSource: es, mouseType: t, mouseCursorPosition: p, mouseButton: .left)
        e?.flags = .maskCommand; e?.post(tap: .cghidEventTap)
    }
    post(.leftMouseDown, from); usleep(120_000)
    for i in 1...25 { let f = CGFloat(i) / 25; post(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * f, y: 16)); usleep(12_000) }
    usleep(150_000)
    post(.leftMouseUp, to); usleep(60_000)
    releaseInput(es, at: to)
    CGWarpMouseCursorPosition(saved); CGAssociateMouseAndMouseCursorPosition(1)
    usleep(400_000)
    setOverflow(expanded: false)
    let stuck = CGEventSource.buttonState(.combinedSessionState, button: .left) || CGEventSource.flagsState(.combinedSessionState).contains(.maskCommand)
    print("moved \(src) \(side) of \(dst) (owner \(owner)); stuckInput=\(stuck)")
    return true
}

func printSlots() {
    let ss = slots()
    let chevron = ss.first { $0.key.hasPrefix("menu-bar-overflow-indicator") }?.frame.minX ?? 0
    print(ss.map { "\(Int($0.frame.minX)):\($0.key)\($0.frame.minX < chevron && !$0.key.hasPrefix("live-activity") ? "(hidden)" : "")" }.joined(separator: "  "))
}
