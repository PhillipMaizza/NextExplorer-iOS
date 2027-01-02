import ComposableArchitecture
import ReducerLaws

struct SampleCall: TestDependencyKey {
    var run: @Sendable (Int) async throws -> Void
    static let testValue = SampleCall { _ in }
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
        case dropsContent
        case failsReloadSilently
        case keepsOldLoad
    }

    enum Phase: Equatable {
        case idle
        case asking
        case busy
        case failed(String)
    }

    @ObservableState
    struct State: Equatable {
        var phase = Phase.idle
        var items: [Int] = []
        var loadFailure: String?
        @Shared(.inMemory("sample.message")) var message = ""
    }

    enum Action {
        case asked
        case confirmed
        case answered(Result<Bool, any Error>)
        case opened(Int)
        case loaded(Result<Int, any Error>)
    }

    enum CancelID: Hashable {
        case call
        case load(Int)
    }

    var fault: Fault?
    @Dependency(SampleCall.self) var call

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .asked:
                guard state.phase != .busy || fault == .sendsTwice || fault == .restartsOnSecondSend
                else { return .none }
                state.phase = .asking
                return .none

            case .confirmed:
                guard state.phase == .asking || fault == .ignoresTheQuestion else { return .none }
                state.phase = .busy
                return .run { [call] send in
                    await send(.answered(Result {
                        try await call.run(0)
                        return true
                    }))
                }
                .cancellable(id: CancelID.call, cancelInFlight: fault == .restartsOnSecondSend)

            case .answered(.success):
                state.phase = .idle
                return .none

            case .answered(.failure):
                answerFailed(&state)
                return .none

            case let .opened(item):
                if fault == .dropsContent {
                    state.items = []
                }
                return .run { [call] send in
                    await send(.loaded(Result {
                        try await call.run(item)
                        return item
                    }))
                }
                .cancellable(id: CancelID.load(fault == .keepsOldLoad ? item : 0), cancelInFlight: true)

            case let .loaded(.success(item)):
                state.items = [item]
                return .none

            case .loaded(.failure):
                state.loadFailure = fault == .failsReloadSilently ? nil : LawFailure.text
                return .none
            }
        }
    }

    private func answerFailed(_ state: inout State) {
        switch fault {
        case .staysBusy:
            break
        case .staysSilent:
            state.phase = .idle
        case .sharedMessage:
            state.phase = .idle
            state.$message.withLock { $0 = LawFailure.text }
        default:
            state.phase = .failed(LawFailure.text)
        }
    }
}
