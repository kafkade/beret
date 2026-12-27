import AppKit
import ApplicationServices

/// Reads MenuBarAgent's status window through the Accessibility API (research R4).
/// Call only off the main thread: Accessibility calls can block.
struct LiveAXTreeSource: AXTreeSource {
    static let agentBundleID = "com.apple.MenuBarAgent"

    func readAgentWindow() throws(AXReadError) -> AXNode {
        try read(keepElements: false).root
    }

    func readForAction() throws(AXReadError) -> any AXActionRead {
        try read(keepElements: true)
    }

    private func read(keepElements: Bool) throws(AXReadError) -> LiveActionRead {
        guard
            let agent = NSRunningApplication.runningApplications(withBundleIdentifier: Self.agentBundleID).first
        else { throw .agentNotRunning }
        let app = AXUIElementCreateApplication(agent.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 1.0)
        let reader = Reader(keepElements: keepElements)
        let windows = reader.attribute(app, kAXWindowsAttribute)
        if reader.apiDisabled { throw .apiDisabled }
        guard let window = (windows as? [AXUIElement])?.first else {
            if let code = reader.firstError { throw .failed(code: code) }
            throw .noWindow
        }
        // Window → wrapper → item, or window → wrapper → hosting view → Apple item.
        let root = reader.node(window, path: [], maxDepth: 3)
        if reader.apiDisabled { throw .apiDisabled }
        return LiveActionRead(root: root, elements: reader.elements)
    }
}

/// A live read with its elements, keyed by path.
private final class LiveActionRead: AXActionRead {
    let root: AXNode
    private let elements: [[Int]: AXUIElement]

    init(root: AXNode, elements: [[Int]: AXUIElement]) {
        self.root = root
        self.elements = elements
    }

    func perform(_ action: String, at path: [Int]) -> AXActionResult {
        guard let element = elements[path] else { return .failed(code: AXError.invalidUIElement.rawValue) }
        AXUIElementSetMessagingTimeout(element, 1.0)
        switch AXUIElementPerformAction(element, action as CFString) {
        case .success: return .done
        case .cannotComplete: return .uncertain
        case .apiDisabled: return .apiDisabled
        case let error: return .failed(code: error.rawValue)
        }
    }
}

/// Copies elements into `AXNode`s, remembering whether Accessibility access was refused
/// anywhere in the tree (a refused nested read must not pass for an empty tree).
private final class Reader {
    let keepElements: Bool
    var elements: [[Int]: AXUIElement] = [:]
    var apiDisabled = false
    var firstError: Int32?
    private var bundleIDs: [pid_t: String] = [:]

    init(keepElements: Bool) {
        self.keepElements = keepElements
    }

    func node(_ element: AXUIElement, path: [Int], maxDepth: Int) -> AXNode {
        if keepElements { elements[path] = element }
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        if bundleIDs[pid] == nil {
            bundleIDs[pid] = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
        }
        var children: [AXNode] = []
        if path.count < maxDepth {
            let elements = attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
            children = elements.enumerated().map { index, child in
                node(child, path: path + [index], maxDepth: maxDepth)
            }
        }
        return AXNode(
            role: string(element, kAXRoleAttribute) ?? "",
            subrole: string(element, kAXSubroleAttribute),
            identifier: string(element, kAXIdentifierAttribute),
            title: string(element, kAXTitleAttribute),
            description: string(element, kAXDescriptionAttribute),
            help: string(element, kAXHelpAttribute),
            pid: pid,
            bundleID: bundleIDs[pid],
            frame: frame(element),
            actions: actions(element),
            children: children,
            token: ElementToken(value: element)
        )
    }

    /// Missing attributes are normal; a refused or failed read is recorded.
    func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        switch error {
        case .success: return value
        case .apiDisabled: apiDisabled = true
        case .noValue, .attributeUnsupported, .notImplemented: break
        default: firstError = firstError ?? error.rawValue
        }
        return nil
    }

    private func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    private func frame(_ element: AXUIElement) -> CGRect? {
        guard
            let position = attribute(element, kAXPositionAttribute),
            let size = attribute(element, kAXSizeAttribute),
            CFGetTypeID(position) == AXValueGetTypeID(),
            CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        // Both values were checked to be AXValues above.
        AXValueGetValue(position as! AXValue, .cgPoint, &point)
        AXValueGetValue(size as! AXValue, .cgSize, &extent)
        return CGRect(origin: point, size: extent)
    }

    private func actions(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        switch AXUIElementCopyActionNames(element, &names) {
        case .success: return names as? [String] ?? []
        case .apiDisabled: apiDisabled = true
        default: break
        }
        return []
    }
}
