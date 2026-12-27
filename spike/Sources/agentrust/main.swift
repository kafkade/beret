import AppKit
import CRustCore
final class D: NSObject, NSApplicationDelegate {
    var item: NSStatusItem?
    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item?.button?.title = "rs"
        let a: [UInt32] = [1, 2, 3, 4], b: [UInt32] = [2, 1, 3, 4]
        print("moves=\(beret_plan_moves(a, b, 4))")
        var info = kinfo_proc(); var size = MemoryLayout<kinfo_proc>.stride; var mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        sysctl(&mib, 4, &info, &size, nil, 0)
        let start = Double(info.kp_proc.p_un.__p_starttime.tv_sec) + Double(info.kp_proc.p_un.__p_starttime.tv_usec) / 1e6
        print(String(format: "launch_ms=%.1f", (Date().timeIntervalSince1970 - start) * 1000)); fflush(stdout)
    }
}
let d = D(); NSApplication.shared.delegate = d; NSApplication.shared.setActivationPolicy(.accessory); NSApplication.shared.run()
