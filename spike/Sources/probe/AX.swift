import AppKit
import ApplicationServices

func ax(_ el: AXUIElement, _ attr: String) -> AnyObject? {
    var v: CFTypeRef?
    let err = AXUIElementCopyAttributeValue(el, attr as CFString, &v)
    return err == .success ? v : nil
}

func axErr(_ el: AXUIElement, _ attr: String) -> AXError {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(el, attr as CFString, &v)
}

func axString(_ el: AXUIElement, _ attr: String) -> String? { ax(el, attr) as? String }

func axPoint(_ el: AXUIElement, _ attr: String = kAXPositionAttribute) -> CGPoint? {
    guard let v = ax(el, attr), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
    var p = CGPoint.zero
    return AXValueGetValue(v as! AXValue, .cgPoint, &p) ? p : nil
}

func axSize(_ el: AXUIElement) -> CGSize? {
    guard let v = ax(el, kAXSizeAttribute), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
    var s = CGSize.zero
    return AXValueGetValue(v as! AXValue, .cgSize, &s) ? s : nil
}

func axChildren(_ el: AXUIElement) -> [AXUIElement] { (ax(el, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }

func axAttrNames(_ el: AXUIElement) -> [String] {
    var names: CFArray?
    return AXUIElementCopyAttributeNames(el, &names) == .success ? (names as? [String] ?? []) : []
}

func axActions(_ el: AXUIElement) -> [String] {
    var names: CFArray?
    return AXUIElementCopyActionNames(el, &names) == .success ? (names as? [String] ?? []) : []
}

func axSettable(_ el: AXUIElement, _ attr: String) -> Bool {
    var b: DarwinBoolean = false
    return AXUIElementIsAttributeSettable(el, attr as CFString, &b) == .success && b.boolValue
}

func describe(_ v: AnyObject?) -> String {
    guard let v else { return "nil" }
    if CFGetTypeID(v) == AXValueGetTypeID() {
        let av = v as! AXValue
        switch AXValueGetType(av) {
        case .cgPoint: var p = CGPoint.zero; AXValueGetValue(av, .cgPoint, &p); return "pt(\(p.x),\(p.y))"
        case .cgSize: var s = CGSize.zero; AXValueGetValue(av, .cgSize, &s); return "size(\(s.width),\(s.height))"
        case .cgRect: var r = CGRect.zero; AXValueGetValue(av, .cgRect, &r); return "rect\(r)"
        case .cfRange: var r = CFRange(); AXValueGetValue(av, .cfRange, &r); return "range(\(r.location),\(r.length))"
        default: return "axvalue"
        }
    }
    if CFGetTypeID(v) == AXUIElementGetTypeID() { return "<element>" }
    if let a = v as? [AnyObject] { return "[\(a.count) items]" }
    return String(describing: v).replacingOccurrences(of: "\n", with: " ")
}

struct StatusItem {
    let pid: pid_t
    let bundleID: String
    let appName: String
    let index: Int
    let element: AXUIElement
    let role: String?
    let subrole: String?
    let identifier: String?
    let title: String?
    let desc: String?
    let help: String?
    let pos: CGPoint?
    let size: CGSize?
    let actions: [String]

    var label: String {
        [identifier, title, desc, help].compactMap { $0 }.filter { !$0.isEmpty }.first ?? "?"
    }
}

func extrasBar(pid: pid_t) -> (AXUIElement?, AXError) {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.3)
    var v: CFTypeRef?
    let e = AXUIElementCopyAttributeValue(app, kAXExtrasMenuBarAttribute as CFString, &v)
    return (e == .success ? (v as! AXUIElement) : nil, e)
}

func enumerateItems(includeApps apps: [NSRunningApplication] = NSWorkspace.shared.runningApplications) -> [StatusItem] {
    var out: [StatusItem] = []
    for app in apps {
        let pid = app.processIdentifier
        guard let bar = extrasBar(pid: pid).0 else { continue }
        for (i, c) in axChildren(bar).enumerated() {
            out.append(StatusItem(
                pid: pid, bundleID: app.bundleIdentifier ?? "?", appName: app.localizedName ?? "?", index: i,
                element: c, role: axString(c, kAXRoleAttribute), subrole: axString(c, kAXSubroleAttribute),
                identifier: axString(c, kAXIdentifierAttribute), title: axString(c, kAXTitleAttribute),
                desc: axString(c, kAXDescriptionAttribute), help: axString(c, kAXHelpAttribute),
                pos: axPoint(c), size: axSize(c), actions: axActions(c)))
        }
    }
    return out.sorted { ($0.pos?.x ?? -1) < ($1.pos?.x ?? -1) }
}

func dumpTree(_ el: AXUIElement, depth: Int, maxDepth: Int) {
    let pad = String(repeating: "  ", count: depth)
    let keys = [kAXRoleAttribute, kAXSubroleAttribute, kAXIdentifierAttribute, kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXValueAttribute, kAXPositionAttribute, kAXSizeAttribute]
    let parts = keys.compactMap { k -> String? in let v = ax(el, k); return v == nil ? nil : "\(k.replacingOccurrences(of: "AX", with: ""))=\(describe(v))" }
    print("\(pad)- \(parts.joined(separator: " ")) actions=\(axActions(el))")
    let extra = axAttrNames(el).filter { !keys.contains($0) && !["AXChildren","AXParent","AXWindow","AXTopLevelUIElement","AXFrame","AXRoleDescription","AXChildrenInNavigationOrder","AXEnabled","AXFocused"].contains($0) }
    if !extra.isEmpty { print("\(pad)    other: " + extra.map { "\($0)\(axSettable(el, $0) ? "*" : "")=\(describe(ax(el, $0)))" }.joined(separator: "; ")) }
    if depth < maxDepth { for c in axChildren(el) { dumpTree(c, depth: depth + 1, maxDepth: maxDepth) } }
}

func axPid(_ el: AXUIElement) -> pid_t { var p: pid_t = 0; AXUIElementGetPid(el, &p); return p }
