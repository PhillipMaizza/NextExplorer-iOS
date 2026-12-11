import ComposableArchitecture
import FilesClient
import Foundation
import WebKit

struct HTMLPageFeature: Reducer {
    struct Staged: Equatable {
        let fileURL: URL
        let contentRules: WKContentRuleList

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.fileURL == rhs.fileURL && lhs.contentRules === rhs.contentRules
        }
    }

    @ObservableState
    struct State: Equatable {
        var staged: Staged?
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
    }

    func reduce(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .stageRequested(request):
            return .run { send in
                let directory = FileManager.default.temporaryDirectory
                    .appendingPathComponent(SessionScratchLocation.htmlPreview, isDirectory: true)
                    .appendingPathComponent(
                        request.cacheKey.replacingOccurrences(of: "/", with: "_"), isDirectory: true
                    )
                guard let mainFileURL = await HTMLPageStaging.writePage(
                          request.html, into: directory, resolveAsset: request.resolveAsset
                      ),
                      let rules = await LocalOnlyContentRules.compiled(),
                      !Task.isCancelled
                else { return }
                await send(.staged(Staged(fileURL: mainFileURL, contentRules: rules)))
            }

        case let .staged(staged):
            state.staged = staged
            return .none
        }
    }
}
