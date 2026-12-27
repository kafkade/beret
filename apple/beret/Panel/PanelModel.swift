import BeretKit

/// One row in the panel (contracts/ui-surfaces.md, "The panel").
struct PanelEntry: Equatable, Sendable, Identifiable {
    enum Kind: Equatable, Sendable {
        case hidden
        case overflowed
    }

    var identity: ItemIdentity
    var kind: Kind
    var appName: String
    /// Tells apart several items of one app; nil when the app has one item.
    var detail: String?
    /// The item's secondary menu needs a simulated click (the opt-in, off by default).
    var secondaryNeedsOptIn: Bool
    /// How many items the app has in the bar; a press refuses a changed bar.
    var appItemCount: Int
    var item: ScannedItem

    var id: ItemIdentity { identity }

    /// What VoiceOver reads. Titles stay on screen; they're never logged.
    var accessibilityLabel: String {
        let state = kind == .hidden ? "hidden" : "overflowed"
        return [appName, detail, state].compactMap { $0 }.joined(separator: ", ")
    }
}

/// What the panel lists: every item that isn't visible right now (FR-009, FR-010).
enum PanelModel {
    /// Hidden items, then overflowed ones, each left to right as in the bar. beret's own
    /// items and items macOS keeps in place are never listed.
    static func entries(
        from items: [MenuBarItem], appName: (ScannedItem) -> String
    ) -> [PanelEntry] {
        let leftToRight = Array(items.reversed())
        var countPerApp: [String: Int] = [:]
        for item in leftToRight { countPerApp[item.scanned.bundleID, default: 0] += 1 }
        var positionInApp: [String: Int] = [:]
        var positions: [ItemIdentity: Int] = [:]
        for item in leftToRight {
            positionInApp[item.scanned.bundleID, default: 0] += 1
            positions[item.identity] = positionInApp[item.scanned.bundleID]
        }

        var labelCounts: [String: Int] = [:]
        for item in leftToRight {
            if let label = item.scanned.label { labelCounts[item.scanned.bundleID + "\u{0}" + label, default: 0] += 1 }
        }

        func entry(_ item: MenuBarItem, _ kind: PanelEntry.Kind) -> PanelEntry {
            let count = countPerApp[item.scanned.bundleID] ?? 0
            let position = positions[item.identity] ?? 0
            var detail: String?
            if count > 1 {
                if let label = item.scanned.label {
                    let repeated = (labelCounts[item.scanned.bundleID + "\u{0}" + label] ?? 0) > 1
                    detail = repeated ? "\(label) (\(position))" : label
                } else {
                    detail = "Item \(position)"
                }
            }
            return PanelEntry(
                identity: item.identity, kind: kind, appName: appName(item.scanned), detail: detail,
                secondaryNeedsOptIn: !item.scanned.actions.contains("AXShowMenu"), appItemCount: count,
                item: item.scanned)
        }

        let listed = leftToRight.filter { !$0.scanned.isBeret && !$0.scanned.isFixed }
        return listed.filter { $0.state == .hidden }.map { entry($0, .hidden) }
            + listed.filter { $0.state == .overflowed }.map { entry($0, .overflowed) }
    }
}
