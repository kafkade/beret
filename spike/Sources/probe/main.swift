import AppKit
import ApplicationServices

func screens() {
    for s in NSScreen.screens {
        let id = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] ?? "?"
        print("screen \(s.localizedName) id=\(id) frame=\(s.frame) visible=\(s.visibleFrame) safeTop=\(s.safeAreaInsets.top)")
        print("  auxTopLeft=\(String(describing: s.auxiliaryTopLeftArea)) auxTopRight=\(String(describing: s.auxiliaryTopRightArea))")
        if let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            print("  notch x-range (screen coords) = \(l.maxX) ..< \(r.minX)  width=\(r.minX - l.maxX)")
        }
    }
}

func notchRange() -> ClosedRange<CGFloat>? {
    guard let s = NSScreen.screens.first(where: { $0.auxiliaryTopLeftArea != nil }),
          let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea else { return nil }
    return (s.frame.minX + l.maxX)...(s.frame.minX + r.minX)
}

func list(verbose: Bool) {
    let t0 = DispatchTime.now()
    let items = enumerateItems()
    let ms = Double(DispatchTime.now().uptimeNanoseconds - t0.uptimeNanoseconds) / 1e6
    let notch = notchRange()
    print(String(format: "%d items in %.1f ms (notch x=%@)", items.count, ms, notch.map { "\($0)" } ?? "none"))
    for it in items {
        var flag = ""
        if let p = it.pos, let s = it.size, let n = notch {
            if p.x + s.width > n.lowerBound && p.x < n.upperBound { flag = " BEHIND-NOTCH" }
        }
        if let p = it.pos, p.x < 0 || p.y < 0 { flag += " OFFSCREEN" }
        print("[\(it.pid) \(it.bundleID) #\(it.index)] role=\(it.role ?? "-")/\(it.subrole ?? "-") id=\(it.identifier ?? "-") title=\(it.title ?? "-") desc=\(it.desc ?? "-") help=\(it.help ?? "-") pos=\(it.pos.map { "\($0.x),\($0.y)" } ?? "-") size=\(it.size.map { "\($0.width)x\($0.height)" } ?? "-") actions=\(it.actions)\(flag)")
        if verbose {
            for a in axAttrNames(it.element) {
                print("    \(a)\(axSettable(it.element, a) ? " (settable)" : "") = \(describe(ax(it.element, a)))")
            }
        }
    }
}

func barsSummary() {
    // which apps expose an extras bar at all, and the bar element itself
    for app in NSWorkspace.shared.runningApplications {
        let (bar, err) = extrasBar(pid: app.processIdentifier)
        if let bar {
            print("\(app.processIdentifier) \(app.bundleIdentifier ?? "?") bar pos=\(String(describing: axPoint(bar))) size=\(String(describing: axSize(bar))) children=\(axChildren(bar).count)")
            for a in axAttrNames(bar) { print("    \(a) = \(describe(ax(bar, a)))") }
        } else if err != .noValue && err != .attributeUnsupported && err != .cannotComplete {
            print("\(app.processIdentifier) \(app.bundleIdentifier ?? "?") err=\(err.rawValue)")
        }
    }
}

func windows() {
    // Window list metadata only (no Screen Recording: names may be absent).
    let info = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    for w in info {
        let layer = w[kCGWindowLayer as String] as? Int ?? 0
        let ownerName = w[kCGWindowOwnerName as String] as? String ?? ""
        if let f = CommandLine.arguments.dropFirst(2).first { guard ownerName.contains(f) else { continue } } else { guard layer >= 20 && layer <= 30 else { continue } }
        let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
        print("win \(w[kCGWindowNumber as String] ?? "?") layer=\(layer) owner=\(w[kCGWindowOwnerName as String] ?? "?")(\(w[kCGWindowOwnerPID as String] ?? "?")) name=\(w[kCGWindowName as String] ?? "-") onscreen=\(w[kCGWindowIsOnscreen as String] ?? "-") bounds=\(b["X"] ?? "?"),\(b["Y"] ?? "?") \(b["Width"] ?? "?")x\(b["Height"] ?? "?")")
    }
}

let args = CommandLine.arguments.dropFirst()
switch args.first ?? "list" {
case "agent": exploreAgent()
case "pressany":
    let a = Array(args.dropFirst())
    pressAny(a[0], action: a.count > 1 ? a[1] : kAXPressAction)
case "activate":
    let a = Array(args.dropFirst())
    activate(a[0], action: a.count > 1 ? a[1] : kAXPressAction, close: a.count > 2 ? a[2] : "toggle")
case "drag":
    let a = Array(args.dropFirst())
    cmdDrag(a[0], toX: CGFloat(Double(a[1])!), toY: CGFloat(Double(a[2])!), mode: a.count > 3 ? a[3] : "pid")
case "order":
    // Visible order (left to right) of everything in MenuBarAgent's window, with overflow flag.
    if let w = agentWindow() {
        let rows = axChildren(w).compactMap { g -> (CGFloat, String)? in
            let k = axChildren(g).first ?? g
            var pid: pid_t = 0; AXUIElementGetPid(k, &pid)
            let name = axString(k, kAXIdentifierAttribute) ?? axString(k, kAXTitleAttribute).flatMap { $0.isEmpty ? nil : $0 } ?? axString(k, kAXHelpAttribute) ?? NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "?"
            let attached = pid == axPid(w) || ax(k, kAXParentAttribute) != nil
            guard let x = axPoint(g)?.x else { return nil }
            return (x, "\(Int(x)):\(name)\(attached ? "" : "(ovf)")")
        }
        print(rows.sorted { $0.0 < $1.0 }.map { $0.1 }.joined(separator: "  "))
    }
case "slots": printSlots()
case "move":
    let a = Array(args.dropFirst())
    let owner = a.first { $0.hasPrefix("--allow-owner=") }.map { String($0.dropFirst("--allow-owner=".count)) }
    _ = move(a[0], side: a[1], of: a[2], allowApple: a.contains("--apple"), allowOwner: owner)
case "agentwins": agentWindowsDump(depth: Int(args.dropFirst().first ?? "2") ?? 2)
case "watch":
    let w = Watcher(quiet: args.contains("--quiet"))
    w.start()
    if args.contains("--snapshot") { for l in w.lastSnapshot { print("  " + l) } }
    withExtendedLifetime(w) { RunLoop.main.run() }
case "cmd":
    // probe cmd <role> <cmd> [item] [value]
    let a = Array(args.dropFirst())
    var info: [String: Any] = ["cmd": a[1]]
    if a.count > 2 { info["item"] = Int(a[2]) ?? 0 }
    if a.count > 3 { info["value"] = Double(a[3]) ?? 0 }
    DistributedNotificationCenter.default().postNotificationName(.init("dev.kafkade.beret.spike.cmd"), object: "dev.kafkade.beret.spike." + a[0], userInfo: info, deliverImmediately: true)
    RunLoop.current.run(until: Date().addingTimeInterval(0.2))
case "press":
    let a = Array(args.dropFirst())
    press(a[0], target: a.count > 1 ? a[1] : "child", action: a.count > 2 ? a[2] : kAXPressAction)
case "detail": agentDetail(match: args.dropFirst().first ?? "beret")
case "trust": print("AXIsProcessTrusted =", AXIsProcessTrusted())
case "screens": screens()
case "list": list(verbose: false)
case "dump": list(verbose: true)
case "bars": barsSummary()
case "windows": windows()
case "tree":
    let bid = args.dropFirst().first ?? "com.apple.MenuBarAgent"
    for app in NSWorkspace.shared.runningApplications where app.bundleIdentifier == bid || "\(app.processIdentifier)" == bid {
        if let bar = extrasBar(pid: app.processIdentifier).0 { dumpTree(bar, depth: 0, maxDepth: 6) }
    }
case "timing":
    for app in NSWorkspace.shared.runningApplications {
        let t0 = DispatchTime.now()
        let (bar, err) = extrasBar(pid: app.processIdentifier)
        let ms = Double(DispatchTime.now().uptimeNanoseconds - t0.uptimeNanoseconds) / 1e6
        print(String(format: "%7.1f ms  err=%5d  children=%2d  %@ (%d) policy=%d", ms, err.rawValue, bar.map { axChildren($0).count } ?? -1, app.bundleIdentifier ?? "?", app.processIdentifier, app.activationPolicy.rawValue))
    }
default: print("usage: probe trust|screens|list|dump|bars|windows")
}
