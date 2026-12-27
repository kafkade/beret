import AppKit
import ApplicationServices
import CoreGraphics
import Synchronization

// Development only (quickstart.md). Output stays on this Mac: `snapshot` lists the
// real menu bar, so never paste it into an issue or commit it.
//
//   beret-diagnostics snapshot       order and placement of every item, right to left
//   beret-diagnostics pointer-trace  log pointer moves until Ctrl-C
//   beret-diagnostics input-state    mouse buttons and modifier keys held right now

// Line-buffered, so traces piped to a file survive Ctrl-C.
setvbuf(stdout, nil, _IOLBF, 0)

let arguments = CommandLine.arguments.dropFirst()

switch arguments.first {
case "snapshot":
    snapshot()
case "pointer-trace":
    pointerTrace()
case "input-state":
    inputState()
default:
    print("usage: beret-diagnostics snapshot | pointer-trace | input-state")
    exit(64)
}

func snapshot() {
    guard AXIsProcessTrusted() else {
        print("needs the Accessibility permission for the terminal that runs it")
        exit(1)
    }
    do {
        let window = try LiveAXTreeSource().readAgentWindow()
        let scan = try BarParser.parse(window, beretBundleID: "com.kafkade.beret")
        print("overflow: \(scan.overflow)  system elements: \(scan.systemElements)")
        for item in scan.items {
            let flags = [item.isFixed ? "fixed" : nil, item.isBeret ? "beret" : nil].compactMap { $0 }
            print(
                "\(item.bundleID)\t\(item.axIdentifier ?? "-")\t\(item.placement)\t\(flags.joined(separator: ","))")
        }
    } catch {
        print("couldn't read the menu bar: \(error)")
        exit(1)
    }
}

func pointerTrace() {
    print("tracing pointer moves; Ctrl-C to stop")
    let last = Mutex(CGEvent(source: nil)?.location ?? .zero)
    // A development tool may poll; beret itself never does.
    Timer.scheduledTimer(withTimeInterval: 0.01, repeats: true) { _ in
        let now = CGEvent(source: nil)?.location ?? .zero
        let moved = last.withLock { previous in
            defer { previous = now }
            return previous != now
        }
        if moved {
            print(String(format: "%.3f\t%.1f,%.1f", Date().timeIntervalSince1970, now.x, now.y))
        }
    }
    RunLoop.main.run()
}

func inputState() {
    let buttons: [(String, CGMouseButton)] = [("left", .left), ("right", .right), ("center", .center)]
    let held = buttons.filter { CGEventSource.buttonState(.combinedSessionState, button: $0.1) }.map(\.0)
    let flags = CGEventSource.flagsState(.combinedSessionState)
    let modifiers: [(String, CGEventFlags)] = [
        ("command", .maskCommand), ("option", .maskAlternate), ("control", .maskControl), ("shift", .maskShift),
    ]
    let down = modifiers.filter { flags.contains($0.1) }.map(\.0)
    print("buttons held: \(held.isEmpty ? "none" : held.joined(separator: ", "))")
    print("modifiers held: \(down.isEmpty ? "none" : down.joined(separator: ", "))")
    exit(held.isEmpty && down.isEmpty ? 0 : 1)
}
