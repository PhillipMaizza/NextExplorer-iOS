import ComposableArchitecture
import FilesClient

enum GalleryLoadPhase<Value: Equatable>: Equatable {
    case loading
    case loaded(Value)
    case failed(String)
}

struct GalleryFetchFeature<Value: Equatable & Sendable>: Reducer {
    @ObservableState
    struct State: Equatable {
        var phase: GalleryLoadPhase<Value> = .loading
        var attempt = 0
    }

    struct Load {
        let isNear: Bool
        let preloaded: Value?
        let failureMessage: String
        let fetch: @Sendable () async throws -> Value
    }

    @CasePathable
    enum Action {
        case loadRequested(Load)
        case retryButtonTapped
        case fetched(Result<Value, FilesClientError>, failureMessage: String)
    }

    var body: some Reducer<State, Action> {
        Reduce(update)
    }

    private func update(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .loadRequested(load):
            guard load.isNear else {
                state.phase = .loading
                return .none
            }
            guard state.phase == .loading else { return .none }
            if let preloaded = load.preloaded {
                state.phase = .loaded(preloaded)
                return .none
            }
            return .run { send in
                guard let result = try? await apiResult(load.fetch), !Task.isCancelled else { return }
                await send(.fetched(result, failureMessage: load.failureMessage))
            }

        case .retryButtonTapped:
            state.phase = .loading
            state.attempt += 1
            return .none

        case let .fetched(.success(value), _):
            state.phase = .loaded(value)
            return .none

        case let .fetched(.failure(error), failureMessage):
            if case .network = error {
                state.phase = .failed(failureMessage)
            } else {
                state.phase = .failed(error.userMessage)
            }
            return .none
        }
    }
}
