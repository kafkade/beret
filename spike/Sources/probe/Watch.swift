import AppKit
import ApplicationServices

/// Event-driven watcher: AXObserver on MenuBarAgent (owns every status item's wrapper) plus NSWorkspace launch/quit.
final class Watcher {
    var observer: AXObserver?
    var counts: [String: Int] = [:]
    let quiet: Bool
    var lastSnapshot: [String] = []
    var rescans = 0
    var pending = false

    init(quiet: Bool) { self.quiet = quiet }

    func snapshot() -> [String] {
        guard let w = agentWindow() else { return [] }
        return axChildren(w).compactMap { g -> String? in
            let k = axChildren(g).first ?? g
            var pid: pid_t = 0; AXUIElementGetPid(k, &pid)
            let bid = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "\(pid)"
            let id = axString(k, kAXIdentifierAttribute) ?? axString(k, kAXTitleAttribute) ?? "?"
            let x = axPoint(g).map { Int($0.x) } ?? -1
            return "\(bid)|\(id)|x=\(x)|attached=\(ax(k, kAXParentAttribute) != nil)"
        }
    }

    // Coalesce bursts of notifications into one rescan on the next runloop turn.
    func scheduleRescan() {
        guard !pending else { return }
        pending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [self] in
            pending = false
            rescans += 1
            let t0 = DispatchTime.now()
            let snap = snapshot()
            let ms = Double(DispatchTime.now().uptimeNanoseconds - t0.uptimeNanoseconds) / 1e6
            let added = Set(snap).subtracting(lastSnapshot), removed = Set(lastSnapshot).subtracting(snap)
            if !quiet && (!added.isEmpty || !removed.isEmpty) {
                print(String(format: "%.3f rescan %.1fms +%@ -%@", Date().timeIntervalSince1970, ms, added.sorted().description, removed.sorted().description))
            }
            lastSnapshot = snap
        }
    }

    func start() {
        guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { print("no agent"); return }
        let pid = agent.processIdentifier
        let cb: AXObserverCallback = { _, el, note, refcon in
            let me = Unmanaged<Watcher>.fromOpaque(refcon!).takeUnretainedValue()
            me.counts[note as String, default: 0] += 1
            if !me.quiet { print(String(format: "%.3f %@ %@", Date().timeIntervalSince1970, note as String, axString(el, kAXIdentifierAttribute) ?? axString(el, kAXRoleAttribute) ?? "?")) }
            if (note as String) != kAXValueChangedNotification { me.scheduleRescan() }
        }
        guard AXObserverCreate(pid, cb, &observer) == .success, let observer else { print("observer failed"); return }
        let app = AXUIElementCreateApplication(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let notes = [kAXCreatedNotification, kAXUIElementDestroyedNotification, kAXMovedNotification, kAXResizedNotification,
                     kAXLayoutChangedNotification, kAXTitleChangedNotification, kAXValueChangedNotification, kAXWindowCreatedNotification]
        var targets: [(String, AXUIElement)] = [("app", app)]
        if let w = agentWindow() { targets.append(("window", w)) }
        if let bar = extrasBar(pid: pid).0 { targets.append(("extrasBar", bar)) }
        for (name, el) in targets {
            let ok = notes.map { n in "\(n.replacingOccurrences(of: "AX", with: "")):\(AXObserverAddNotification(observer, el, n as CFString, refcon).rawValue)" }
            print("registered on \(name): \(ok.joined(separator: " "))")
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        let nc = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            nc.addObserver(forName: n, object: nil, queue: .main) { [self] note in
                counts[n.rawValue, default: 0] += 1
                let a = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                if !quiet { print(String(format: "%.3f %@ %@", Date().timeIntervalSince1970, n.rawValue, a?.bundleIdentifier ?? "?")) }
                scheduleRescan()
            }
        }
        lastSnapshot = snapshot()
        print("watching; \(lastSnapshot.count) items")
        signal(SIGINT, SIG_IGN)
        let src = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        src.setEventHandler { [self] in
            print("counts: \(counts) rescans=\(rescans)"); exit(0)
        }
        src.resume()
        sigsrc = src
    }
    var sigsrc: DispatchSourceSignal?
}
