import ComposableArchitecture
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ChangeLawTests {
    private struct Refused: Error {}

    private func law(asked: Bool = true) -> ChangeLaw<Sample> {
        ChangeLaw(
            \.answered,
            state: Sample.State(isAsked: asked),
            closed: { Sample.State() },
            trigger: .confirmed,
            retry: [.asked, .confirmed]
        ) { values, held in
            values[SampleCall.self] = SampleCall { try await held() }
        }
    }

    @Test("A reducer without a fault keeps every law, also when it reports through shared state", arguments: [
        nil, Sample.Fault.sharedMessage,
    ])
    func aSoundReducerPasses(fault: Sample.Fault?) async {
        await law().check(Sample(fault: fault), failure: Refused())
    }

    @Test("Each fault breaks a law", arguments: [
        Sample.Fault.sendsTwice, .restartsOnSecondSend, .staysSilent, .staysBusy, .ignoresTheQuestion,
    ])
    func aFaultIsFound(fault: Sample.Fault) async {
        await withKnownIssue {
            await law().check(Sample(fault: fault), failure: Refused())
        }
    }

    @Test("A trigger that never calls the server is reported instead of waiting for it")
    func aTriggerWithoutACallIsFound() async {
        await withKnownIssue {
            await law(asked: false).check(Sample(), failure: Refused())
        }
    }
}

struct SampleCall: TestDependencyKey {
    var run: @Sendable () async throws -> Void
    static let testValue = SampleCall(run: {})
}

@Reducer
struct Sample {
    enum Fault: CaseIterable {
        case sendsTwice
        case restartsOnSecondSend
        case staysSilent
        case staysBusy
        case ignoresTheQuestion
        case sharedMessage
    }

    @ObservableState
    struct State: Equatable {
        var isAsked = false
        var phase = DataPhase.idle
        @Shared(.inMemory("sample.message")) var message = ""
    }

    enum DataPhase: Equatable {
        case idle
        case busy
        case failed
    }

    enum Action {
        case asked
        case confirmed
        case answered(Result<Bool, any Error>)
    }

    enum CancelID {
        case call
    }

    var fault: Fault?
    @Dependency(SampleCall.self) var call

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .asked:
                state.isAsked = true
                return .none

            case .confirmed:
                guard state.isAsked || fault == .ignoresTheQuestion,
                      state.phase != .busy || fault == .sendsTwice || fault == .restartsOnSecondSend
                else { return .none }
                state.phase = .busy
                let call = call
                return .run { send in
                    await send(.answered(Result {
                        try await call.run()
                        return true
                    }))
                }
                .cancellable(id: CancelID.call, cancelInFlight: fault == .restartsOnSecondSend)

            case .answered(.success):
                state.phase = .idle
                return .none

            case .answered(.failure):
                switch fault {
                case .staysBusy:
                    return .none
                case .staysSilent:
                    state.phase = .idle
                case .sharedMessage:
                    state.phase = .idle
                    state.$message.withLock { $0 = "refused" }
                default:
                    state.phase = .failed
                }
                return .none
            }
        }
    }
}
