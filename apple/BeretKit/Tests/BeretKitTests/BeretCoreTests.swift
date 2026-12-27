import Testing

@testable import BeretKit

@Suite struct BeretCoreTests {
    @Test func versionComesFromTheCore() async throws {
        #expect(try await BeretCore().version() == "0.1.0")
    }

    @Test func identitiesRoundTripThroughTheBoundary() async throws {
        let core = BeretCore()
        let items = [
            RawItem(bundleId: "com.example.multi", axIdentifier: nil),
            RawItem(bundleId: "com.example.multi", axIdentifier: "named"),
        ]
        let identities = try await core.identities(for: items)
        #expect(identities.map(\.key) == [.ordinal(position: 0), .ax(identifier: "named")])
        let matches = try await core.match(saved: identities, live: identities)
        #expect(matches.count == 2)
    }

    @Test func coreErrorsArriveAsCoreErrors() async {
        let layout = Layout(schemaVersion: 99, shown: [], hidden: [])
        await #expect(throws: BeretCoreError.self) {
            try await BeretCore().validate(layout)
        }
        do {
            try await BeretCore().call { try probeError() }
            Issue.record("probeError should throw")
        } catch {
            #expect(error as? BeretCoreError == .core(.InvalidLayout(reason: "probe")))
        }
    }
}
