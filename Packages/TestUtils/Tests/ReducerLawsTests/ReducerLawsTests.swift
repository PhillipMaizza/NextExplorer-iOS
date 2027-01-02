import ComposableArchitecture
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ReducerLawsTests {
    private struct Refused: Error {}

    private func change(path: [Sample.Action] = [.asked, .confirmed]) -> ChangeLaw<Sample> {
        ChangeLaw<Sample>(\.answered, state: Sample.State(), path: path) { values, held in
            values[SampleCall.self] = SampleCall { _ in try await held() }
        }
    }

    private var reload: ReloadLaw<Sample> {
        ReloadLaw<Sample>(
            \.loaded, state: Sample.State(items: [1]), load: .opened(2), keeps: { $0.items }
        ) { values, held in
            values[SampleCall.self] = SampleCall { _ in try await held() }
        }
    }

    private var stale: StaleAnswerLaw<Sample> {
        StaleAnswerLaw<Sample>(
            \.loaded,
            state: Sample.State(),
            start: [.opened(1)],
            then: [.opened(2)]
        ) { values, held in
            values[SampleCall.self] = SampleCall { _ in try await held() }
        }
    }

    private func checkAll(_ fault: Sample.Fault?) async {
        await change().check(Sample(fault: fault), failure: Refused())
        await reload.check(Sample(fault: fault), failure: Refused())
        await stale.check(Sample(fault: fault))
    }

    @Test("A reducer without a fault keeps every law, also when it reports through shared state", arguments: [
        nil, Sample.Fault.sharedMessage,
    ])
    func aSoundReducerPasses(fault: Sample.Fault?) async {
        await checkAll(fault)
    }

    @Test("Each fault breaks a law", arguments: Sample.Fault.allCases.filter { $0 != .sharedMessage })
    func aFaultIsFound(fault: Sample.Fault) async {
        await withKnownIssue {
            await checkAll(fault)
        }
    }

    @Test("A path that never calls the server is reported instead of waiting for it")
    func aPathWithoutACallIsFound() async {
        await withKnownIssue {
            await change(path: [.confirmed]).check(Sample(), failure: Refused())
        }
    }
}
