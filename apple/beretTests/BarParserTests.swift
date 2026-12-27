import CoreGraphics
import Testing

@testable import beret

@Suite struct BarParserTests {
    let beret = "com.kafkade.beret"

    @Test func readsItemsRightToLeftWithPlacementAndFixedItems() throws {
        let window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        let scan = try BarParser.parse(window, beretBundleID: beret)

        #expect(scan.items.map(\.bundleID) == [
            "com.apple.MenuBarAgent", "com.apple.systemuiserver", "com.kafkade.beret", "com.example.named",
            "com.example.multi", "com.example.multi", "com.example.multi",
        ])
        #expect(scan.overflow == .collapsed(x: 1060))
        #expect(scan.systemElements == 1)
        #expect(scan.items[0].isFixed)
        #expect(scan.items[0].axIdentifier == "com.apple.menuextra.clock")
        #expect(scan.items[2].isBeret)
        #expect(scan.items[3].axIdentifier == "named.item")
        #expect(scan.items[4].placement == .visible)
        #expect(scan.items[5].placement == .inOverflow)
        #expect(scan.items[6].placement == .inOverflow)
    }

    @Test func selfCheckPassesOnTheExpectedShape() throws {
        let window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        let result = BarParser.selfCheck(window, beretBundleID: beret, beretItemIdentifier: BeretStatusItems.itemIdentifier)
        #expect((try? result.get()) != nil)
    }

    @Test func selfCheckRefusesAnUnexpectedElement() throws {
        let window = try FixtureAXTreeSource(named: "changed-tree").readAgentWindow()
        let result = BarParser.selfCheck(window, beretBundleID: beret, beretItemIdentifier: BeretStatusItems.itemIdentifier)
        #expect(throws: SelfCheckFailure.unexpectedElement(role: "AXRemoteStatusView")) { try result.get() }
    }

    @Test func aWrapperWithMoreThanOneItemFailsTheSelfCheck() throws {
        var window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        let index = try #require(window.children.firstIndex { $0.role == "AXGroup" && $0.children.first?.bundleID == "com.example.named" })
        window.children[index].children.append(window.children[index].children[0])
        #expect(throws: SelfCheckFailure.unexpectedElement(role: "AXGroup")) {
            try BarParser.parse(window, beretBundleID: beret)
        }
    }

    @Test func anIndicatorBesideAnAppleModuleIsNotAnItem() throws {
        // macOS 27.3 draws the location arrow inside Control Center's hosting view.
        var window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        let index = try #require(window.children.firstIndex { $0.children.first?.subrole == "AXHostingView" })
        let before = try BarParser.parse(window, beretBundleID: beret)
        window.children[index].children[0].children.insert(
            AXNode(
                role: "AXImage", identifier: "location.fill", pid: 100, bundleID: "com.apple.MenuBarAgent",
                frame: CGRect(x: 1590, y: 8, width: 10, height: 16)),
            at: 0)
        let scan = try BarParser.parse(window, beretBundleID: beret)
        #expect(scan.items == before.items.map { item in
            var item = item
            if item.path.count == 3 && item.path[0] == index { item.path[2] = 1 }
            return item
        })
        #expect(scan.systemElements == before.systemElements + 1)
    }

    @Test func aHostingViewWithTwoItemsFailsTheSelfCheck() throws {
        var window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        let index = try #require(window.children.firstIndex { $0.children.first?.subrole == "AXHostingView" })
        let hosting = window.children[index].children[0]
        window.children[index].children[0].children.append(hosting.children[0])
        #expect(throws: SelfCheckFailure.unexpectedElement(role: "AXHostingView")) {
            try BarParser.parse(window, beretBundleID: beret)
        }
    }

    @Test func beretsDividerMustBeLeftOfItsItem() throws {
        var window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        let divider = AXNode(
            role: "AXGroup", pid: 100, bundleID: "com.apple.MenuBarAgent", frame: CGRect(x: 1350, y: 0, width: 40, height: 33),
            children: [
                AXNode(
                    role: "AXButton", identifier: BeretStatusItems.dividerIdentifier, pid: 300, bundleID: beret,
                    frame: CGRect(x: 1350, y: 4, width: 40, height: 24))
            ])
        window.children.append(divider)
        let result = BarParser.selfCheck(window, beretBundleID: beret, beretItemIdentifier: BeretStatusItems.itemIdentifier)
        #expect(throws: SelfCheckFailure.beretItemsOutOfOrder) { try result.get() }
    }

    @Test func aZeroLengthDividerInsideBeretsItemIsFine() throws {
        // Measured on macOS 27.3: item x 1035–1074, zero-length divider reported at x 1064, 2 pt wide.
        var window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        window.children.append(
            AXNode(
                role: "AXGroup", pid: 100, bundleID: "com.apple.MenuBarAgent", frame: CGRect(x: 1310, y: 0, width: 2, height: 33),
                children: [
                    AXNode(
                        role: "AXButton", identifier: BeretStatusItems.dividerIdentifier, pid: 300, bundleID: beret,
                        frame: CGRect(x: 1310, y: 4, width: 2, height: 24))
                ]))
        let result = BarParser.selfCheck(window, beretBundleID: beret, beretItemIdentifier: BeretStatusItems.itemIdentifier)
        #expect((try? result.get()) != nil)
    }

    @Test func selfCheckRequiresBeretsOwnItem() throws {
        let window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        let result = BarParser.selfCheck(window, beretBundleID: "com.example.other", beretItemIdentifier: BeretStatusItems.itemIdentifier)
        #expect(throws: SelfCheckFailure.beretItemMissing) { try result.get() }
    }
}
