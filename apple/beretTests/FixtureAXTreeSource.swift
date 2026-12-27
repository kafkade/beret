import Foundation
import Synchronization
import Testing

@testable import beret

/// Reads an anonymised fixture tree from the test bundle, and records the actions
/// performed on it. Fixtures never contain a real menu bar listing.
struct FixtureAXTreeSource: AXTreeSource {
    let window: AXNode?
    let error: AXReadError?
    let actions = ActionLog()

    init(named name: String) throws {
        let url = try #require(Bundle(for: FixtureBundleToken.self).url(forResource: name, withExtension: "json"))
        window = try JSONDecoder().decode(AXNode.self, from: Data(contentsOf: url))
        error = nil
    }

    init(error: AXReadError) {
        window = nil
        self.error = error
    }

    func readAgentWindow() throws(AXReadError) -> AXNode {
        if let error { throw error }
        guard let window else { throw .noWindow }
        return window
    }

    func readForAction() throws(AXReadError) -> any AXActionRead {
        FixtureActionRead(root: try readAgentWindow(), log: actions)
    }
}

/// What the fixture's actions did, and what the next one returns.
final class ActionLog: Sendable {
    private let state = Mutex<(performed: [String], result: AXActionResult, hold: Bool)>(([], .done, false))
    /// Signalled when an action starts; a held action waits on `release`.
    let started = DispatchSemaphore(value: 0)
    private let release = DispatchSemaphore(value: 0)

    var performed: [String] { state.withLock { $0.performed } }

    func respond(with result: AXActionResult) { state.withLock { $0.result = result } }

    /// The next action blocks, like `AXPress` while the menu it opened is showing.
    func holdNextAction() { state.withLock { $0.hold = true } }

    func releaseHeldAction() { release.signal() }

    fileprivate func record(_ action: String, _ path: [Int]) -> AXActionResult {
        let (result, hold) = state.withLock { state in
            state.performed.append("\(action) \(path.map(String.init).joined(separator: "."))")
            defer { state.hold = false }
            return (state.result, state.hold)
        }
        started.signal()
        if hold { release.wait() }
        return result
    }
}

private struct FixtureActionRead: AXActionRead {
    let root: AXNode
    let log: ActionLog

    func perform(_ action: String, at path: [Int]) -> AXActionResult {
        log.record(action, path)
    }
}

final class FixtureBundleToken {}
