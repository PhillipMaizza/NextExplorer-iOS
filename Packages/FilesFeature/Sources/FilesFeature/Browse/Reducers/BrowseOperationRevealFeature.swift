import ComposableArchitecture
import Foundation

@Reducer
struct BrowseOperationRevealFeature {
    enum Phase: Equatable {
        case hidden
        case waiting
        case shown
        case closed
    }

    @ObservableState
    struct State: Equatable {
        var phase = Phase.hidden
        let id = UUID()
    }

    enum Action: Equatable {
        case runningChanged(Bool)
        case delayElapsed
        case toastDismissed
    }

    private struct DelayID: Hashable {
        let id: UUID
    }

    static let delay: Duration = .milliseconds(700)

    @Dependency(\.continuousClock) var clock

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .runningChanged(true):
                state.phase = .waiting
                return .run { send in
                    try await clock.sleep(for: Self.delay)
                    await send(.delayElapsed)
                }
                .cancellable(id: DelayID(id: state.id), cancelInFlight: true)

            case .runningChanged(false):
                state.phase = .hidden
                return .cancel(id: DelayID(id: state.id))

            case .delayElapsed:
                if state.phase == .waiting {
                    state.phase = .shown
                }
                return .none

            case .toastDismissed:
                state.phase = .closed
                return .none
            }
        }
    }
}
