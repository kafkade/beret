import CoreGraphics

/// The accessibility identifiers of beret's own two status items.
enum BeretItemIdentifiers {
    static let item = "com.kafkade.beret.item"
    static let divider = "com.kafkade.beret.divider"
}

/// Whether an item is in the bar or collapsed into macOS's overflow.
enum ItemPlacement: Equatable, Sendable {
    case visible
    case inOverflow
}

/// macOS's own overflow control, if the bar has one right now.
enum OverflowState: Equatable, Sendable {
    case absent
    case collapsed(x: CGFloat)
    case expanded(x: CGFloat)
}

/// One status item as read from MenuBarAgent, before it has an identity.
struct ScannedItem: Equatable, Sendable {
    var bundleID: String
    var axIdentifier: String?
    var pid: Int32
    var frame: CGRect
    var placement: ItemPlacement
    /// macOS won't let any manager move it (Clock, Control Center).
    var isFixed: Bool
    /// One of beret's own items.
    var isBeret: Bool
    /// For display only; never logged without `.private`.
    var label: String?
    var actions: [String]
    /// Child indices from the window to the item's element, within one read.
    var path: [Int] = []
    /// The live element, equal across reads (nil in fixtures without tokens).
    var token: ElementToken?
}

/// One read of the bar. Items are right to left, the order macOS lays them out in.
struct BarScan: Equatable, Sendable {
    var items: [ScannedItem]
    var overflow: OverflowState
    /// Live-activity pills, camera and microphone indicators: never items.
    var systemElements: Int
}

/// Why the self-check refused the tree (FR-027). Carries no item data.
enum SelfCheckFailure: Error, Equatable, Sendable {
    case unreadable(AXReadError)
    case notAWindow(role: String)
    case noItems
    case unexpectedElement(role: String)
    case missingFrame
    case beretItemMissing
    /// beret's divider isn't to the left of beret's item.
    case beretItemsOutOfOrder
}

/// Turns MenuBarAgent's tree into a `BarScan`, refusing anything that doesn't look
/// like the macOS 27.3 shape (ADR 0001, contracts/item-controller.md). Pure, so the
/// fixtures test it without a menu bar.
enum BarParser {
    static let overflowIdentifier = "menu-bar-overflow-indicator"
    static let expandedOverflowIdentifier = "menu-bar-overflow-indicator-expanded"
    static let fixedIdentifiers: Set<String> = [
        "com.apple.menuextra.clock",
        "com.apple.menuextra.controlcenter",
    ]
    /// Roles seen on macOS 27.3: apps' items are `AXButton`s, Apple's modules are
    /// `AXMenuBarItem`s inside an `AXHostingView`, and one systemuiserver extra
    /// reports `AXUnknown`.
    static let itemRoles: Set<String> = ["AXButton", "AXMenuBarItem", "AXUnknown"]

    static func parse(_ window: AXNode, beretBundleID: String) throws(SelfCheckFailure) -> BarScan {
        guard window.role == "AXWindow" else { throw .notAWindow(role: window.role) }
        var overflow = OverflowState.absent
        var systemElements = 0
        var found: [(frame: CGRect, element: AXNode, path: [Int])] = []

        for (index, child) in window.children.enumerated() {
            guard let frame = child.frame else { throw .missingFrame }
            switch child.role {
            case "AXButton" where child.identifier == overflowIdentifier:
                overflow = .collapsed(x: frame.minX)
            case "AXButton" where child.identifier == expandedOverflowIdentifier:
                overflow = .expanded(x: frame.minX)
            case "AXGroup":
                // Every wrapper holds exactly one item (macOS 27.3, ADR 0001).
                guard child.children.count == 1 else { throw .unexpectedElement(role: "AXGroup") }
                var element = child.children[0]
                var path = [index, 0]
                if element.role == "AXGroup", element.subrole == "AXHostingView" {
                    // One item, plus the indicators macOS draws beside it (the location
                    // arrow next to Control Center, `AXImage` "location.fill" on 27.3).
                    let indicators = element.children.filter { $0.role == "AXImage" }
                    let others = element.children.indices.filter { element.children[$0].role != "AXImage" }
                    guard others.count == 1 else { throw .unexpectedElement(role: "AXHostingView") }
                    systemElements += indicators.count
                    path.append(others[0])
                    element = element.children[others[0]]
                }
                guard itemRoles.contains(element.role) else {
                    throw .unexpectedElement(role: element.role)
                }
                found.append((element.frame ?? frame, element, path))
            default:
                systemElements += 1
            }
        }
        guard !found.isEmpty else { throw .noItems }

        let overflowX: CGFloat? =
            switch overflow {
            case .absent: nil
            case .collapsed(let x), .expanded(let x): x
            }
        let items = found
            .sorted { $0.frame.minX > $1.frame.minX }
            .map { frame, element, path in
                let bundleID = element.bundleID ?? "pid.\(element.pid)"
                return ScannedItem(
                    bundleID: bundleID,
                    axIdentifier: element.identifier,
                    pid: element.pid,
                    frame: frame,
                    placement: overflowX.map { frame.midX < $0 } == true ? .inOverflow : .visible,
                    isFixed: element.identifier.map(fixedIdentifiers.contains) ?? false,
                    isBeret: bundleID == beretBundleID,
                    label: [element.title, element.description, element.help]
                        .compactMap { $0 }.first { !$0.isEmpty },
                    actions: element.actions,
                    path: path,
                    token: element.token
                )
            }
        return BarScan(items: items, overflow: overflow, systemElements: systemElements)
    }

    /// The launch self-check: the tree parses, and beret's own item is in it.
    /// Wider than this, the divider is hiding something and its position matters.
    static let minimumDividerWidth: CGFloat = 4

    static func selfCheck(
        _ window: AXNode, beretBundleID: String, beretItemIdentifier: String,
        beretDividerIdentifier: String = BeretItemIdentifiers.divider
    ) -> Result<BarScan, SelfCheckFailure> {
        do throws(SelfCheckFailure) {
            let scan = try parse(window, beretBundleID: beretBundleID)
            guard let item = scan.items.first(where: { $0.isBeret && $0.axIdentifier == beretItemIdentifier }) else {
                return .failure(.beretItemMissing)
            }
            // Once the divider has width (it's hiding something), it must be left of beret's
            // item, or hiding would push the wrong side. At zero length its frame means
            // nothing: on macOS 27.3 it reports 2 pt inside beret's item (2026-12-27).
            if let divider = scan.items.first(where: { $0.isBeret && $0.axIdentifier == beretDividerIdentifier }),
                divider.frame.width > minimumDividerWidth, divider.frame.minX > item.frame.minX
            {
                return .failure(.beretItemsOutOfOrder)
            }
            return .success(scan)
        } catch {
            return .failure(error)
        }
    }
}
