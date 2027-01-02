import ComposableArchitecture
import FilesTextViewer
import Foundation
import WebKit

@Reducer
struct HTMLPageFeature {
    struct Staged: Equatable {
        let fileURL: URL
        let contentRules: WKContentRuleList

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.fileURL == rhs.fileURL && lhs.contentRules === rhs.contentRules
        }
    }

    enum Phase: Equatable {
        case staging
        case staged(Staged)
        case failed
    }

    @ObservableState
    struct State: Equatable {
        var phase = Phase.staging
        var link: URL?
    }

    struct Request {
        let cacheKey: String
        let html: String
        let resolveAsset: @Sendable (String) async -> URL?
    }

    @CasePathable
    enum Action {
        case stageRequested(Request)
        case staged(Staged)
        case stagingFailed
        case linkTapped(URL)
        case linkConfirmed
        case linkCancelled
    }

    @Dependency(\.htmlStaging) var htmlStaging
    @Dependency(\.openURL) var openURL

    var body: some Reducer<State, Action> {
        Reduce(update)
    }

    private func update(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .stageRequested(request):
            state.phase = .staging
            return .run { send in
                guard let mainFileURL = await htmlStaging.stage(request.cacheKey, request.html, request.resolveAsset),
                      let rules = await LocalOnlyContentRules.compiled()
                else {
                    if !Task.isCancelled {
                        await send(.stagingFailed)
                    }
                    return
                }
                guard !Task.isCancelled else { return }
                await send(.staged(Staged(fileURL: mainFileURL, contentRules: rules)))
            }

        case let .staged(staged):
            state.phase = .staged(staged)
            return .none

        case let .linkTapped(link):
            guard let scheme = link.scheme?.lowercased(), ["http", "https"].contains(scheme) else { return .none }
            state.link = link
            return .none

        case .linkCancelled:
            state.link = nil
            return .none

        case .linkConfirmed:
            guard let link = state.link else { return .none }
            state.link = nil
            return .run { [openURL] _ in await openURL(link) }

        case .stagingFailed:
            state.phase = .failed
            return .none
        }
    }
}
