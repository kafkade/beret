import BeretKit
import CoreGraphics
import Testing

@testable import beret

@Suite struct PanelModelTests {
    func item(
        _ bundle: String, _ position: UInt32, x: CGFloat, _ state: ItemState, label: String? = nil,
        actions: [String] = ["AXPress"], beret: Bool = false, fixed: Bool = false
    ) -> MenuBarItem {
        MenuBarItem(
            identity: ItemIdentity(bundleId: bundle, key: .ordinal(position: position)),
            scanned: ScannedItem(
                bundleID: bundle, axIdentifier: nil, pid: 1, frame: CGRect(x: x, y: 0, width: 30, height: 24),
                placement: state == .visible ? .visible : .inOverflow, isFixed: fixed, isBeret: beret, label: label,
                actions: actions),
            state: state)
    }

    // Items are right to left, as MenuBarModel provides them.
    var bar: [MenuBarItem] {
        [
            item("com.example.beret", 0, x: 1300, .visible, beret: true),
            item("com.example.solo", 0, x: 1200, .visible),
            item("com.example.multi", 0, x: 1100, .overflowed, label: "Uploads"),
            item("com.example.multi", 1, x: 1050, .hidden),
            item("com.example.solo2", 0, x: 1040, .overflowed, actions: ["AXPress", "AXShowMenu"]),
            item("com.example.clock", 0, x: 1020, .overflowed, fixed: true),
        ]
    }

    @Test func hiddenFirstThenOverflowedEachLeftToRight() {
        let entries = PanelModel.entries(from: bar) { $0.bundleID }
        #expect(entries.map(\.identity.bundleId) == ["com.example.multi", "com.example.solo2", "com.example.multi"])
        #expect(entries.map(\.kind) == [.hidden, .overflowed, .overflowed])
    }

    @Test func itemsOfOneAppAreToldApartAndSingleItemsAreNot() {
        let entries = PanelModel.entries(from: bar) { $0.bundleID }
        // The multi app's left item has no title, so it gets its position.
        #expect(entries[0].detail == "Item 1")
        #expect(entries[2].detail == "Uploads")
        #expect(entries[1].detail == nil)
    }

    @Test func secondaryMenusNeedTheOptInUnlessTheItemOffersShowMenu() {
        let entries = PanelModel.entries(from: bar) { $0.bundleID }
        #expect(entries[0].secondaryNeedsOptIn)
        #expect(!entries[1].secondaryNeedsOptIn)
    }

    @Test func beretsOwnAndFixedItemsAreNeverListed() {
        let entries = PanelModel.entries(from: bar) { $0.bundleID }
        #expect(!entries.contains { $0.item.isBeret || $0.item.isFixed })
    }

    @Test func aBarWithNothingOutOfReachIsEmpty() {
        let visible = [item("com.example.solo", 0, x: 1200, .visible)]
        #expect(PanelModel.entries(from: visible) { $0.bundleID }.isEmpty)
    }

    @Test func repeatedTitlesGetTheirPositionAndCountsComeFromTheWholeBar() {
        let twins = [
            item("com.example.twin", 0, x: 1100, .overflowed, label: "Sync"),
            item("com.example.twin", 1, x: 1050, .overflowed, label: "Sync"),
        ]
        let entries = PanelModel.entries(from: twins) { $0.bundleID }
        #expect(entries.map(\.detail) == ["Sync (1)", "Sync (2)"])
        #expect(entries.map(\.appItemCount) == [2, 2])
    }

    @Test func voiceOverReadsTheAppTheItemAndItsState() {
        let entries = PanelModel.entries(from: bar) { $0.bundleID }
        #expect(entries[2].accessibilityLabel == "com.example.multi, Uploads, overflowed")
    }
}
