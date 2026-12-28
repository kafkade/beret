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
//   beret-diagnostics indicators     the bar's elements that aren't items (pills, indicators)
//   beret-diagnostics indicators --watch   print each change, timestamped, until Ctrl-C
//   beret-diagnostics panel          the rows of beret's open panel, as VoiceOver reads them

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
case "indicators":
    if arguments.dropFirst().first == "--watch" { watchIndicators() } else { indicators() }
case "panel":
    panelRows()
default:
    print("usage: beret-diagnostics snapshot | pointer-trace | input-state | indicators | panel")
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

/// Everything in MenuBarAgent's window that isn't an item: live-activity pills, the
/// camera and microphone indicators, the location arrow inside a hosting view, and the
/// 27.3 transparency indicator if it appears there (spike #31). Roles and identifiers
/// only, never titles.
func indicators() {
    guard AXIsProcessTrusted() else {
        print("needs the Accessibility permission for the terminal that runs it")
        exit(1)
    }
    do {
        let lines = try indicatorLines()
        print(lines.isEmpty ? "none" : lines.joined(separator: "\n"))
    } catch {
        print("couldn't read the menu bar: \(error)")
        exit(1)
    }
}

func indicatorLines() throws -> [String] {
    let window = try LiveAXTreeSource().readAgentWindow()
    var lines: [String] = []
    for child in window.children {
        guard child.role == "AXGroup" else {
            if child.identifier?.hasPrefix(BarParser.overflowIdentifier) != true {
                lines.append("\(child.role)\t\(child.subrole ?? "-")\t\(child.identifier ?? "-")")
            }
            continue
        }
        for hosting in child.children where hosting.subrole == "AXHostingView" {
            for image in hosting.children where image.role == "AXImage" {
                lines.append("\(image.role)\t\(image.subrole ?? "-")\t\(image.identifier ?? "-")")
            }
            // More than one non-image child fails beret's self-check: show them all.
            let others = hosting.children.filter { $0.role != "AXImage" }
            if others.count > 1 {
                for other in others {
                    lines.append("in-hosting-view\t\(other.role)\t\(other.subrole ?? "-")\t\(other.identifier ?? "-")")
                }
            }
        }
    }
    return lines
}

func watchIndicators() {
    guard AXIsProcessTrusted() else {
        print("needs the Accessibility permission for the terminal that runs it")
        exit(1)
    }
    print("watching the bar's indicators; Ctrl-C to stop")
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm:ss.SSS"
    let last = Mutex<[String]?>(nil)
    // A development tool may poll; beret itself never does.
    Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
        let lines = (try? indicatorLines()) ?? ["unreadable"]
        let changed = last.withLock { previous in
            defer { previous = lines }
            return previous != lines
        }
        guard changed else { return }
        let stamp = formatter.string(from: Date())
        print(lines.isEmpty ? "\(stamp)\tnone" : lines.map { "\(stamp)\t\($0)" }.joined(separator: "\n"))
    }
    RunLoop.main.run()
}

/// The rows of beret's panel while it's open: index, whether selected, and the label
/// VoiceOver reads. Lets scripts pick beret's test items and never press anything else.
func panelRows() {
    guard AXIsProcessTrusted() else {
        print("needs the Accessibility permission for the terminal that runs it")
        exit(1)
    }
    guard let beret = NSRunningApplication.runningApplications(withBundleIdentifier: "com.kafkade.beret").first
    else {
        print("beret isn't running")
        exit(1)
    }
    func value(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var result: AnyObject?
        AXUIElementCopyAttributeValue(element, name as CFString, &result)
        return result
    }
    var rows: [(String, Bool)] = []
    func walk(_ element: AXUIElement) {
        if value(element, kAXRoleAttribute) as? String == kAXButtonRole,
            let label = value(element, kAXDescriptionAttribute) as? String, !label.isEmpty
        {
            rows.append((label, value(element, kAXSelectedAttribute) as? Bool ?? false))
        }
        for child in value(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { walk(child) }
    }
    let app = AXUIElementCreateApplication(beret.processIdentifier)
    // The panel is beret's only untitled window.
    for window in value(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
    where (value(window, kAXTitleAttribute) as? String ?? "").isEmpty {
        walk(window)
    }
    guard !rows.isEmpty else {
        print("the panel isn't open")
        exit(1)
    }
    for (index, row) in rows.enumerated() {
        print("\(index)\t\(row.1 ? "selected" : "-")\t\(row.0)")
    }
}
