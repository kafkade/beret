import Testing

@testable import BeretKit

/// A panic disables the core for the whole process, so scripts/test-beretkit.sh
/// runs these tests last, in their own pass.
@Suite struct BeretCorePanicTests {
    @Test func aPanicMakesTheCoreUnavailable() async {
        do {
            try await BeretCore().call { try probePanic() }
            Issue.record("probePanic should throw")
        } catch {
            #expect(error as? BeretCoreError == .coreUnavailable)
        }
        do {
            _ = try await BeretCore().version()
            Issue.record("the core should stay unavailable after a panic")
        } catch {
            #expect(error as? BeretCoreError == .coreUnavailable)
        }
    }
}
