import ComposableArchitecture
import FilesTextViewer
import Foundation

@Reducer
struct TextDocumentFeature {
    struct PrettyVersion: Equatable {
        let source: String
        let text: String
    }

    @ObservableState
    struct State: Equatable {
        var renderedMarkdownHTML = ""
        var pretty: PrettyVersion?
    }

    @CasePathable
    enum Action {
        case markdownRequested(content: String?, isMarkdown: Bool)
        case markdownRendered(String)
        case prettyPrintRequested(text: String, kind: String)
        case prettyPrinted(PrettyVersion)
    }

    var body: some Reducer<State, Action> {
        Reduce(update)
    }

    private func update(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .markdownRequested(content, isMarkdown):
            guard isMarkdown else {
                state.renderedMarkdownHTML = ""
                return .none
            }
            return .run { send in
                let source = content ?? ""
                let html = await Task.detached(priority: .userInitiated) {
                    MarkdownRenderer.html(from: source)
                }.value
                if !Task.isCancelled {
                    await send(.markdownRendered(html))
                }
            }

        case let .markdownRendered(html):
            state.renderedMarkdownHTML = html
            return .none

        case let .prettyPrintRequested(source, kind):
            #if os(macOS)
                return .run { send in
                    let formatted = await Task.detached(priority: .userInitiated) {
                        PrettyText.format(source, kind: kind)
                    }.value
                    guard !Task.isCancelled, let formatted else { return }
                    await send(.prettyPrinted(PrettyVersion(source: source, text: formatted)))
                }
            #else
                return .none
            #endif

        case let .prettyPrinted(pretty):
            state.pretty = pretty
            return .none
        }
    }
}
