import AppKit
import BeretKit
import CoreGraphics
import Dispatch
import Testing

@testable import beret

@Suite struct ItemLocatorTests {
    let scan: BarScan

    init() throws {
        let window = try FixtureAXTreeSource(named: "overflowed-bar").readAgentWindow()
        scan = try BarParser.parse(window, beretBundleID: "com.kafkade.beret")
    }

    func request(
        _ bundle: String, _ key: IdentityKey, count: Int, ax: String? = nil, pid: Int32? = nil,
        token: ElementToken? = nil, secondary: Bool = false, optIn: Bool = false, generation: Int = 0
    ) -> ActivationRequest {
        let pids = ["com.example.multi": Int32(201), "com.example.named": 202, "com.apple.MenuBarAgent": 100, "com.example.dup": 9]
        return ActivationRequest(
            identity: ItemIdentity(bundleId: bundle, key: key), appItemCount: count, axIdentifier: ax,
            pid: pid ?? pids[bundle] ?? 0, token: token, secondary: secondary, secondaryClickOptIn: optIn,
            generation: generation)
    }

    @Test func ordinalsPickSiblingsOfOneAppRightToLeft() throws {
        #expect(try ItemLocator.locate(request("com.example.multi", .ordinal(position: 0), count: 3), in: scan).path == [5, 0])
        #expect(try ItemLocator.locate(request("com.example.multi", .ordinal(position: 1), count: 3), in: scan).path == [4, 0])
        #expect(try ItemLocator.locate(request("com.example.multi", .ordinal(position: 2), count: 3), in: scan).path == [3, 0])
    }

    @Test func axKeysAndAppleModulesInsideHostingViews() throws {
        let named = request("com.example.named", .ax(identifier: "named.item"), count: 1, ax: "named.item")
        #expect(try ItemLocator.locate(named, in: scan).path == [6, 0])
        let clock = request(
            "com.apple.MenuBarAgent", .ax(identifier: "com.apple.menuextra.clock"), count: 1,
            ax: "com.apple.menuextra.clock")
        #expect(try ItemLocator.locate(clock, in: scan).path == [0, 0, 0])
    }

    @Test func aChangedAppIsRefusedNotGuessed() {
        // A sibling appeared or vanished since the panel was drawn.
        #expect(throws: ActivationError.barChanged) {
            try ItemLocator.locate(request("com.example.multi", .ordinal(position: 1), count: 2), in: scan)
        }
        // An item that now has a usable identifier no longer has this ordinal identity.
        #expect(throws: ActivationError.barChanged) {
            try ItemLocator.locate(request("com.example.named", .ordinal(position: 0), count: 1), in: scan)
        }
        #expect(throws: ActivationError.notFound) {
            try ItemLocator.locate(request("com.example.multi", .ordinal(position: 7), count: 3), in: scan)
        }
    }

    @Test func aTokenPressesTheElementShownEvenAfterSiblingsSwappedOrRetitled() throws {
        func item(_ token: String, _ x: CGFloat, label: String?) -> ScannedItem {
            ScannedItem(
                bundleID: "com.example.twin", axIdentifier: nil, pid: 7, frame: CGRect(x: x, y: 0, width: 20, height: 20),
                placement: .inOverflow, isFixed: false, isBeret: false, label: label, actions: ["AXPress"],
                path: [Int(x)], token: ElementToken(value: token))
        }
        let shown = ElementToken(value: "element-A")
        // Same labels, and no labels: position can't tell them apart; the token can.
        for label in ["Sync", nil] as [String?] {
            let swapped = BarScan(
                items: [item("element-B", 30, label: label), item("element-A", 20, label: label)], overflow: .absent,
                systemElements: 0)
            let located = try ItemLocator.locate(
                request("com.example.twin", .ordinal(position: 0), count: 2, pid: 7, token: shown), in: swapped)
            #expect(located.path == [20])
        }
        // A title that changed (a clock, a timer) doesn't stop the press.
        let retitled = BarScan(items: [item("element-A", 30, label: "T1 :42")], overflow: .absent, systemElements: 0)
        #expect(try ItemLocator.locate(request("com.example.twin", .ordinal(position: 0), count: 1, pid: 7, token: shown), in: retitled).path == [30])
    }

    @Test func aVanishedElementOrARelaunchedAppIsRefused() {
        let other = BarScan(
            items: [
                ScannedItem(
                    bundleID: "com.example.twin", axIdentifier: nil, pid: 8, frame: .zero, placement: .visible,
                    isFixed: false, isBeret: false, label: nil, actions: ["AXPress"], path: [1],
                    token: ElementToken(value: "element-A"))
            ], overflow: .absent, systemElements: 0)
        #expect(throws: ActivationError.barChanged) {
            try ItemLocator.locate(
                request("com.example.twin", .ordinal(position: 0), count: 1, pid: 8, token: ElementToken(value: "gone")), in: other)
        }
        #expect(throws: ActivationError.barChanged) {
            try ItemLocator.locate(
                request("com.example.twin", .ordinal(position: 0), count: 1, pid: 7, token: ElementToken(value: "element-A")),
                in: other)
        }
        // Without tokens, a different process is refused too.
        #expect(throws: ActivationError.barChanged) {
            try ItemLocator.locate(
                request("com.example.named", .ax(identifier: "named.item"), count: 1, ax: "named.item", pid: 999), in: scan)
        }
    }

    @Test func identifiersCompareByteForByteAsInTheCore() throws {
        func item(_ ax: String, _ x: CGFloat) -> ScannedItem {
            ScannedItem(
                bundleID: "com.example.dup", axIdentifier: ax, pid: 9, frame: CGRect(x: x, y: 0, width: 20, height: 20),
                placement: .visible, isFixed: false, isBeret: false, label: nil, actions: ["AXPress"], path: [Int(x)])
        }
        let composed = "caf\u{E9}"
        let decomposed = "cafe\u{301}"
        // Equal to Swift's `==`, different bytes: both are unique, as beret-core sees them.
        let bar = BarScan(items: [item(composed, 30), item(decomposed, 20)], overflow: .absent, systemElements: 0)
        let located = try ItemLocator.locate(
            request("com.example.dup", .ax(identifier: decomposed), count: 2, ax: decomposed), in: bar)
        #expect(located.path == [20])
    }

    @Test func emptyAndDuplicateIdentifiersFallBackToOrdinalsAsInTheCore() throws {
        func item(_ ax: String?, _ x: CGFloat) -> ScannedItem {
            ScannedItem(
                bundleID: "com.example.dup", axIdentifier: ax, pid: 9, frame: CGRect(x: x, y: 0, width: 20, height: 20),
                placement: .visible, isFixed: false, isBeret: false, label: nil, actions: ["AXPress"], path: [Int(x)])
        }
        let bar = BarScan(items: [item("same", 30), item("same", 20), item(nil, 10), item("", 5)], overflow: .absent, systemElements: 0)
        #expect(try ItemLocator.locate(request("com.example.dup", .ordinal(position: 1), count: 4, ax: "same"), in: bar).path == [20])
        #expect(try ItemLocator.locate(request("com.example.dup", .ordinal(position: 3), count: 4, ax: ""), in: bar).path == [5])
        #expect(throws: ActivationError.notFound) {
            try ItemLocator.locate(request("com.example.dup", .ax(identifier: "same"), count: 4, ax: "same"), in: bar)
        }
    }

    @Test func secondaryMenusUseTheNativeActionOrNeedTheOptIn() throws {
        let clock = try ItemLocator.locate(
            request("com.apple.MenuBarAgent", .ax(identifier: "com.apple.menuextra.clock"), count: 1, ax: "com.apple.menuextra.clock"),
            in: scan)
        let named = try ItemLocator.locate(
            request("com.example.named", .ax(identifier: "named.item"), count: 1, ax: "named.item"), in: scan)

        #expect(try ItemLocator.action(for: request("x", .ordinal(position: 0), count: 1), item: named) == "AXPress")
        #expect(try ItemLocator.action(for: request("x", .ordinal(position: 0), count: 1, secondary: true), item: clock) == "AXShowMenu")
        #expect(throws: ActivationError.needsSecondaryClickOptIn) {
            try ItemLocator.action(for: request("x", .ordinal(position: 0), count: 1, secondary: true), item: named)
        }
        #expect(throws: ActivationError.simulatedClickUnavailable) {
            try ItemLocator.action(for: request("x", .ordinal(position: 0), count: 1, secondary: true, optIn: true), item: named)
        }
    }
}

@Suite struct ActivationWorkerTests {
    func controller(_ source: FixtureAXTreeSource, _ generation: TrustGeneration = TrustGeneration()) -> MenuBarAgent27Controller {
        MenuBarAgent27Controller(source: source, beretBundleID: "com.kafkade.beret", generation: generation, environment: [:])
    }

    let multiMiddle = ActivationRequest(
        identity: ItemIdentity(bundleId: "com.example.multi", key: .ordinal(position: 1)), appItemCount: 3,
        axIdentifier: nil, pid: 201, token: nil, secondary: false, secondaryClickOptIn: false, generation: 0)

    @Test func pressesTheLocatedElementOnly() async throws {
        let source = try FixtureAXTreeSource(named: "overflowed-bar")
        #expect(try await controller(source).activate(multiMiddle) == .opened)
        #expect(source.actions.performed == ["AXPress 4.0"])
    }

    @Test func requestsFromBeforeAccessWasLostAreDropped() async throws {
        let source = try FixtureAXTreeSource(named: "overflowed-bar")
        let generation = TrustGeneration()
        generation.bump()
        await #expect(throws: ActivationError.stale) { try await controller(source, generation).activate(multiMiddle) }
        #expect(source.actions.performed.isEmpty)
    }

    @Test func refusedAccessAndSlowAppsAreReportedNotRetried() async throws {
        let source = try FixtureAXTreeSource(named: "overflowed-bar")
        source.actions.respond(with: .apiDisabled)
        await #expect(throws: ActivationError.accessibilityLost) { try await controller(source).activate(multiMiddle) }
        source.actions.respond(with: .uncertain)
        #expect(try await controller(source).activate(multiMiddle) == .uncertain)
        #expect(source.actions.performed.count == 2)

        await #expect(throws: ActivationError.accessibilityLost) {
            try await controller(FixtureAXTreeSource(error: .apiDisabled)).activate(multiMiddle)
        }
    }

    @Test func aSecondaryRequestWithoutANativeMenuPerformsNothing() async throws {
        let source = try FixtureAXTreeSource(named: "overflowed-bar")
        var secondary = multiMiddle
        secondary.secondary = true
        await #expect(throws: ActivationError.needsSecondaryClickOptIn) { try await controller(source).activate(secondary) }
        #expect(source.actions.performed.isEmpty)
    }

    @Test func scansContinueWhileAPressIsHeldOpen() async throws {
        let source = try FixtureAXTreeSource(named: "overflowed-bar")
        let controller = controller(source)
        source.actions.holdNextAction()
        let request = multiMiddle
        let press = Task { try await controller.activate(request) }
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                source.actions.started.wait()
                continuation.resume()
            }
        }
        // The press is blocked, like AXPress with its menu open; a scan still completes.
        let scan = try await controller.scan()
        #expect(scan.items.count == 7)
        source.actions.releaseHeldAction()
        #expect(try await press.value == .opened)
    }
}

@MainActor
@Suite struct TrustMonitorTests {
    @Test func reportsChangesAndChecksOnceMoreShortlyAfter() {
        final class Trust { var value = true }
        let trust = Trust()
        var scheduled: [@MainActor () -> Void] = []
        var changes: [Bool] = []
        let monitor = TrustMonitor(readTrust: { trust.value }, schedule: { _, work in scheduled.append(work) })
        monitor.onChange = { changes.append($0) }

        // The notification arrives before the change takes effect.
        monitor.recheck()
        #expect(changes.isEmpty)
        #expect(scheduled.count == 1)
        monitor.recheck()
        #expect(scheduled.count == 1)

        trust.value = false
        scheduled.removeFirst()()
        #expect(changes == [false])
        #expect(!monitor.isTrusted)
    }

    final class Readings {
        var trusted = true
        var changes: [Bool] = []
    }

    func started(_ readings: Readings, center: NotificationCenter) -> TrustMonitor {
        let monitor = TrustMonitor(
            readTrust: { readings.trusted }, workspaceCenter: center, schedule: { _, work in work() })
        monitor.onChange = { readings.changes.append($0) }
        monitor.start()
        return monitor
    }

    /// Spike #13: macOS didn't announce a revocation; another app becoming active is the
    /// next moment beret checks (spec 001 D7).
    @Test func anotherAppBecomingActiveNoticesALostPermission() async throws {
        let readings = Readings()
        let center = NotificationCenter()
        let monitor = started(readings, center: center)
        defer { monitor.stop() }

        readings.trusted = false
        center.post(name: NSWorkspace.didActivateApplicationNotification, object: nil)
        for _ in 0..<50 where readings.changes.isEmpty { try await Task.sleep(for: .milliseconds(10)) }

        #expect(readings.changes == [false])
        #expect(!monitor.isTrusted)
    }

    @Test func stoppingFromTheChangeCallbackCancelsTheFollowUp() {
        let readings = Readings()
        var scheduled: [@MainActor () -> Void] = []
        let monitor = TrustMonitor(
            readTrust: { readings.trusted }, workspaceCenter: NotificationCenter(),
            schedule: { _, work in scheduled.append(work) })
        monitor.onChange = { _ in monitor.stop() }

        readings.trusted = false
        monitor.recheck()
        #expect(scheduled.isEmpty)
    }

    @Test func aCheckPendingAtStopNeverReports() {
        let readings = Readings()
        var scheduled: [@MainActor () -> Void] = []
        let monitor = TrustMonitor(
            readTrust: { readings.trusted }, workspaceCenter: NotificationCenter(),
            schedule: { _, work in scheduled.append(work) })
        var verified = false
        monitor.verify { _ in verified = true }
        monitor.stop()
        scheduled.forEach { $0() }
        #expect(!verified)
    }

    @Test func wakingWithThePermissionUnchangedReportsNothing() async throws {
        let readings = Readings()
        let center = NotificationCenter()
        let monitor = started(readings, center: center)
        defer { monitor.stop() }

        center.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        try await Task.sleep(for: .milliseconds(100))

        #expect(readings.changes.isEmpty)
    }
}

@Suite struct PanelWindowFrameTests {
    @Test func centredUnderTheNotchAndKeptOnScreen() {
        let notched = NotchGeometry.compute(
            displayID: 1, screenFrame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
            visibleFrame: CGRect(x: 0, y: 0, width: 1728, height: 1084), safeAreaTop: 32,
            auxiliaryTopLeft: CGRect(x: 0, y: 1085, width: 771.5, height: 32),
            auxiliaryTopRight: CGRect(x: 956.5, y: 1085, width: 771.5, height: 32))
        let frame = PanelWindow.frame(size: CGSize(width: 320, height: 200), on: notched)
        #expect(frame.midX == 864)
        #expect(frame.maxY <= notched.menuBarRect.minY)

        let small = NotchGeometry.compute(
            displayID: 2, screenFrame: CGRect(x: 0, y: 0, width: 300, height: 400),
            visibleFrame: CGRect(x: 0, y: 0, width: 300, height: 367), safeAreaTop: 0,
            auxiliaryTopLeft: nil, auxiliaryTopRight: nil)
        let clamped = PanelWindow.frame(size: CGSize(width: 320, height: 500), on: small)
        #expect(small.screenFrame.contains(clamped))
    }
}
