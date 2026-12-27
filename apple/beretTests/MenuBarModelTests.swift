import BeretKit
import CoreGraphics
import Testing

@testable import beret

@MainActor
@Suite struct MenuBarModelTests {
    func model(_ source: any AXTreeSource, hidden: Set<ItemIdentity> = []) -> MenuBarModel {
        MenuBarModel(
            controller: MenuBarAgent27Controller(source: source, beretBundleID: "com.kafkade.beret", environment: [:]),
            core: BeretCore(),
            hiddenIdentities: { hidden })
    }

    @Test func startsReadyAndGivesEachItemOfAnAppItsOwnIdentity() async throws {
        let model = model(try FixtureAXTreeSource(named: "overflowed-bar"))
        await model.start()

        #expect(model.phase == .ready)
        let multi = model.items.filter { $0.identity.bundleId == "com.example.multi" }
        #expect(multi.map(\.identity.key) == [.ordinal(position: 0), .ordinal(position: 1), .ordinal(position: 2)])
        #expect(model.items.first { $0.identity.bundleId == "com.example.named" }?.identity.key == .ax(identifier: "named.item"))
        #expect(multi.map(\.state) == [.visible, .overflowed, .overflowed])
        #expect(model.items.first?.state == .fixed)
    }

    @Test func overflowedItemsInTheHiddenSetAreHidden() async throws {
        let hiddenItem = ItemIdentity(bundleId: "com.example.multi", key: .ordinal(position: 2))
        let model = model(try FixtureAXTreeSource(named: "overflowed-bar"), hidden: [hiddenItem])
        await model.start()

        #expect(model.items.first { $0.identity == hiddenItem }?.state == .hidden)
    }

    @Test func anUnexpectedTreeMeansSafeMode() async throws {
        let model = model(try FixtureAXTreeSource(named: "changed-tree"))
        await model.start()

        #expect(model.phase == .safeMode(.selfCheckFailed(.unexpectedElement(role: "AXRemoteStatusView"))))
        #expect(model.items.isEmpty)
    }

    @Test func anUnreadableBarMeansSafeMode() async {
        let model = model(FixtureAXTreeSource(error: .noWindow))
        await model.start()

        #expect(model.phase == .safeMode(.selfCheckFailed(.unreadable(.noWindow))))
    }

    @Test func refusedAccessResetsAndAsksForATrustCheckInsteadOfSafeMode() async {
        let model = model(FixtureAXTreeSource(error: .apiDisabled))
        var lost = 0
        model.onAccessibilityLost = { lost += 1 }
        await model.start()

        #expect(model.phase == .untrusted)
        #expect(lost == 1)
    }

    @Test func safeModeDropsItemsAndStopsReading() async throws {
        let model = model(try FixtureAXTreeSource(named: "overflowed-bar"))
        await model.start()
        model.enterSafeMode(.watcherUnavailable)

        #expect(model.phase == .safeMode(.watcherUnavailable))
        await model.refresh()
        #expect(model.items.isEmpty)
    }

    @Test func aResetForgetsEverythingRead() async throws {
        let model = model(try FixtureAXTreeSource(named: "overflowed-bar"))
        await model.start()
        model.reset()

        #expect(model.phase == .untrusted)
        #expect(model.items.isEmpty)
        await model.refresh()
        #expect(model.items.isEmpty)
    }
}

@MainActor
@Suite struct ChangeCoalescerTests {
    @Test func aBurstOfSignalsIsEmittedOnce() {
        var scheduled: [@MainActor () -> Void] = []
        var emitted: [Set<BarChange>] = []
        let coalescer = ChangeCoalescer(
            schedule: { _, work in scheduled.append(work) },
            emit: { emitted.append($0) })

        coalescer.signal(.layout)
        coalescer.signal(.apps)
        coalescer.signal(.layout)
        #expect(scheduled.count == 1)
        scheduled.removeFirst()()
        #expect(emitted == [[.layout, .apps]])

        coalescer.signal(.screens)
        #expect(scheduled.count == 1)
    }
}

@Suite struct AppPhaseTests {
    @Test func onlyReadyAndApplyingAllowHiding() {
        #expect(AppPhase.ready.allowsHiding)
        #expect(AppPhase.applying.allowsHiding)
        #expect(!AppPhase.selfCheck.allowsHiding)
        #expect(!AppPhase.safeMode(.coreUnavailable).allowsHiding)
    }

    @Test func safeModeCanOnlyBeLeftThroughAnotherSelfCheck() {
        let safe = AppPhase.safeMode(.coreUnavailable)
        #expect(!safe.canMove(to: .ready))
        // A session whose watcher failed shows everything without ever being ready.
        #expect(AppPhase.untrusted.canMove(to: .safeMode(.watcherUnavailable)))
        #expect(safe.canMove(to: .selfCheck))
        #expect(safe.canMove(to: .untrusted))
    }
}

/// A controller whose chosen scan waits until released, so a newer scan can finish first.
private actor HeldController: ItemController {
    private let scans: [BarScan]
    private let holdCall: Int
    private var calls = 0
    private var held: CheckedContinuation<Void, Never>?
    private var heldStarted: CheckedContinuation<Void, Never>?

    init(scans: [BarScan], holdCall: Int = 2) {
        self.scans = scans
        self.holdCall = holdCall
    }

    func selfCheck() -> SelfCheckResult { .passed }

    func scan() async throws(SelfCheckFailure) -> BarScan {
        calls += 1
        let call = calls
        if call == holdCall {
            heldStarted?.resume()
            await withCheckedContinuation { held = $0 }
        }
        return scans[min(call - 1, scans.count - 1)]
    }

    func waitUntilHeld() async {
        if held != nil { return }
        await withCheckedContinuation { heldStarted = $0 }
    }

    func release() { held?.resume() }

    nonisolated func activate(_ request: ActivationRequest) async throws(ActivationError) -> ActivationOutcome { .opened }
}

@MainActor
@Suite struct MenuBarModelOrderingTests {
    func bar(_ bundles: [String]) -> BarScan {
        BarScan(
            items: bundles.enumerated().map { index, bundle in
                ScannedItem(
                    bundleID: bundle, axIdentifier: nil, pid: 1, frame: CGRect(x: 1000 - index * 40, y: 0, width: 30, height: 24),
                    placement: .visible, isFixed: false, isBeret: false, label: nil, actions: ["AXPress"])
            }, overflow: .absent, systemElements: 0)
    }

    @Test func notReadyUntilTheFirstReadIsIn() async {
        let controller = HeldController(scans: [bar(["com.example.a"])], holdCall: 1)
        let model = MenuBarModel(controller: controller, core: BeretCore())
        let starting = Task { await model.start() }
        await controller.waitUntilHeld()
        #expect(model.phase == .selfCheck)
        #expect(model.items.isEmpty)

        await controller.release()
        await starting.value
        #expect(model.phase == .ready)
        #expect(model.items.count == 1)
    }

    @Test func anOlderReadThatFinishesLateNeverOverwritesANewerOne() async {
        // Scan 1: start. Scan 2: held (older). Scan 3: newer, finishes first.
        let controller = HeldController(scans: [bar(["com.example.a"]), bar(["com.example.old"]), bar(["com.example.new"])])
        let model = MenuBarModel(controller: controller, core: BeretCore())
        await model.start()

        let older = Task { await model.refresh() }
        await controller.waitUntilHeld()
        await model.refresh()
        #expect(model.items.map(\.identity.bundleId) == ["com.example.new"])

        await controller.release()
        await older.value
        #expect(model.items.map(\.identity.bundleId) == ["com.example.new"])
    }
}
