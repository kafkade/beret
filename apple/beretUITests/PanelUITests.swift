import AppKit
import XCTest

/// The panel end to end on the live menu bar (quickstart Scenario 2), using only beret's
/// own test items and the keyboard. Run with `bash scripts/test-ui.sh`, hands off the
/// keyboard and mouse, and never beside another app's UI tests. Needs beret allowed in
/// System & App Protection Override and a bar full enough that the test items overflow;
/// otherwise the tests skip.
@MainActor
final class PanelUITests: XCTestCase {
    private let beret = XCUIApplication()
    private let testItems = XCUIApplication(bundleIdentifier: "com.kafkade.beret.testitems")
    /// Where the test items note each menu or popover they open (`--report`): another
    /// app's status-item menu isn't reliably visible to XCUITest queries.
    private let report = FileManager.default.temporaryDirectory
        .appendingPathComponent("beret-ui-\(UUID().uuidString).txt")

    private var openedCount: Int {
        ((try? String(contentsOf: report, encoding: .utf8)) ?? "").split(separator: "\n").count
    }

    override func setUp() async throws {
        continueAfterFailure = false
        // Test items from earlier runs share labels with this run's, and their menus open
        // in another process. scripts/test-ui.sh quits them first.
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: "com.kafkade.beret.testitems")
        if !others.isEmpty {
            XCTFail("other test items are running: quit them first (scripts/test-ui.sh does)")
        }
    }

    override func tearDown() async throws {
        testItems.terminate()
        beret.terminate()
        try? FileManager.default.removeItem(at: report)
    }

    /// Launches beret and confirms the suggested hotkey (development builds ask on every
    /// launch). The setup window appears only once the self-check has passed.
    private func launchReadyBeret(environment: [String: String] = [:]) throws {
        beret.launchEnvironment = environment
        beret.launch()
        let setup = beret.windows["beret's shortcut"]
        guard setup.waitForExistence(timeout: 15) else {
            throw XCTSkip("beret isn't ready: allow it in System & App Protection Override (quickstart Scenario 1)")
        }
        setup.buttons["Use ⌃⌘B"].firstMatch.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(setup.waitForNonExistence(timeout: 5), "the hotkey setup didn't close")
    }

    private func pressHotkey() {
        beret.typeKey("b", modifierFlags: [.control, .command])
    }

    /// The panel's rows, as VoiceOver reads them.
    private var rows: XCUIElementQuery {
        beret.buttons.matching(NSPredicate(format: "label ENDSWITH ', overflowed' OR label ENDSWITH ', hidden'"))
    }

    private func openPanel() throws -> [String] {
        pressHotkey()
        guard rows.firstMatch.waitForExistence(timeout: 3) else {
            XCTFail("the panel didn't open from ⌃⌘B")
            return []
        }
        return rows.allElementsBoundByIndex.map(\.label)
    }

    func testEveryTestItemOpensFromTheKeyboardWithoutMovingThePointer() throws {
        testItems.launchArguments = ["--items", "6", "--popover", "--report", report.path]
        testItems.launch()
        try launchReadyBeret()

        let labels = try openPanel()
        let testRows = labels.indices.filter { labels[$0].hasPrefix("beret test items, ") }
        beret.typeKey(.escape, modifierFlags: [])
        guard !testRows.isEmpty else {
            throw XCTSkip("no test item overflowed: the bar has room for them")
        }

        for index in testRows {
            let pointer = NSEvent.mouseLocation
            let labelsNow = try openPanel()
            // Only ever press beret's test items: stop if the list changed under us.
            guard labelsNow.indices.contains(index), labelsNow[index].hasPrefix("beret test items, ") else {
                XCTFail("the panel changed; pressed nothing")
                return
            }
            for _ in 0..<index { beret.typeKey(.downArrow, modifierFlags: []) }
            let before = openedCount
            beret.typeKey(.return, modifierFlags: [])

            let deadline = Date().addingTimeInterval(2)
            while openedCount == before, Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }
            XCTAssertGreaterThan(openedCount, before, "\(labelsNow[index]): no menu or popover opened")
            XCTAssertFalse(rows.firstMatch.exists, "the panel stayed open after the choice")
            XCTAssertEqual(NSEvent.mouseLocation, pointer, "the pointer moved")
            testItems.typeKey(.escape, modifierFlags: [])
        }
    }

    func testEscapeClosesThePanel() throws {
        testItems.launchArguments = ["--items", "6"]
        testItems.launch()
        try launchReadyBeret()

        let labels = try openPanel()
        XCTAssertFalse(labels.isEmpty)
        beret.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(rows.firstMatch.waitForNonExistence(timeout: 2), "Esc didn't close the panel")
    }

    func testSettingsShowItsContent() throws {
        beret.launchEnvironment = ["BERET_OPEN_SETTINGS": "1"]
        beret.launch()
        let settings = beret.windows["beret Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        XCTAssertTrue(settings.buttons["Change…"].waitForExistence(timeout: 2), "Settings opened without its content")
        XCTAssertGreaterThan(settings.frame.height, 100)
    }
}
