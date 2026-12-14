import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization

@Reducer
struct LocalCopyFeature {
    enum Phase: Equatable {
        case downloading
        case failed(String)
        case ready(URL)
    }

    @ObservableState
    struct State: Equatable {
        var phase = Phase.downloading
        var attempt = 0

        var failureMessage: String? {
            if case let .failed(message) = phase {
                message
            } else {
                nil
            }
        }

        var readyURL: URL? {
            if case let .ready(url) = phase {
                url
            } else {
                nil
            }
        }
    }

    @CasePathable
    enum Action {
        case downloadRequested(FileItem, serverURL: URL)
        case retryButtonTapped
        case downloaded(URL)
        case downloadFailed(String)
    }

    @Dependency(\.filesClient) private var filesClient

    var body: some Reducer<State, Action> {
        Reduce(update)
    }

    private func update(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .downloadRequested(item, serverURL):
            guard state.failureMessage == nil else { return .none }
            return .run { send in
                do {
                    let fileURL = try await filesClient.previewFile(serverURL, item)
                    guard !Task.isCancelled else { return }
                    await send(.downloaded(fileURL))
                } catch {
                    noteSessionExpiry(error)
                    guard !Task.isCancelled else { return }
                    await send(.downloadFailed(
                        (error as? FilesClientError)?.userMessage ?? L10n.TextPreview.loadFailed
                    ))
                }
            }

        case .retryButtonTapped:
            state.phase = .downloading
            state.attempt += 1
            return .none

        case let .downloaded(url):
            state.phase = .ready(url)
            return .none

        case let .downloadFailed(message):
            state.phase = .failed(message)
            return .none
        }
    }
}
