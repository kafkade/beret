import AppKit
import ApplicationServices

/// Cmd-drags a *test* status item (owned by a BeretSpike helper) to a point in the bar.
/// mode "pid": events posted only to MenuBarAgent (cursor untouched); "hid": posted to the HID tap (cursor moves, restored after).
func cmdDrag(_ ident: String, toX: CGFloat, toY: CGFloat, mode: String) {
    guard let w = agentWindow() else { return }
    var source: AXUIElement?
    for g in axChildren(w) { for k in axChildren(g) where axString(k, kAXIdentifierAttribute) == ident { source = k } }
    guard let src = source else { print("source not found"); return }
    var pid: pid_t = 0; AXUIElementGetPid(src, &pid)
    guard let owner = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier, owner.hasPrefix("dev.kafkade.beret.spike.") else {
        print("REFUSED: \(ident) is not a test item"); return
    }
    guard let p = axPoint(src), let s = axSize(src) else { return }
    let from = CGPoint(x: p.x + s.width / 2, y: p.y + s.height / 2)
    let to = CGPoint(x: toX, y: toY)
    guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { return }
    let saved = CGEvent(source: nil)?.location ?? .zero
    let es = CGEventSource(stateID: .hidSystemState)
    func post(_ type: CGEventType, _ at: CGPoint) {
        guard let e = CGEvent(mouseEventSource: es, mouseType: type, mouseCursorPosition: at, mouseButton: .left) else { return }
        e.flags = .maskCommand
        if mode == "pid" { e.postToPid(agent.processIdentifier) } else { e.post(tap: .cghidEventTap) }
    }
    let t0 = Date()
    print("drag \(ident) from \(from) to \(to) mode=\(mode) cursor=\(saved)")
    post(.leftMouseDown, from); usleep(120_000)
    let steps = 25
    for i in 1...steps {
        let f = CGFloat(i) / CGFloat(steps)
        post(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * f, y: from.y + (to.y - from.y) * f)); usleep(12_000)
    }
    usleep(150_000)
    post(.leftMouseUp, to)
    usleep(50_000)
    if mode != "pid" {
        // Clear the synthetic Command flag so it doesn't stick in the session's modifier state.
        if let f = CGEvent(source: es) { f.type = .flagsChanged; f.flags = []; f.post(tap: .cghidEventTap) }
        CGWarpMouseCursorPosition(saved); CGAssociateMouseAndMouseCursorPosition(1)
    }
    let after = CGEvent(source: nil)?.location ?? .zero
    print(String(format: "done in %.0f ms; cursor restored=%@ (now %@)", Date().timeIntervalSince(t0) * 1000, after == saved ? "yes" : "NO", "\(after)"))
}
