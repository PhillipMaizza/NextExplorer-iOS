import ComposableArchitecture
@testable import FilesPreview
import FilesTextViewer
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TextDocumentFeatureTests {
    private enum Constants {
        static let markdown = "# Title"
        static let compactJSON = "[1,2,3]"
    }

    private func makeStore(_ state: TextDocumentFeature.State = .init()) -> TestStoreOf<TextDocumentFeature> {
        TestStore(initialState: state) { TextDocumentFeature() }
    }

    @Test
    func aMarkdownFileIsRenderedToHTML() async {
        let store = makeStore()
        await store.send(.markdownRequested(content: Constants.markdown, isMarkdown: true))
        await store
            .receive(\.markdownRendered) { $0.renderedMarkdownHTML = MarkdownRenderer.html(from: Constants.markdown) }
        #expect(store.state.renderedMarkdownHTML.contains("Title"))
    }

    @Test
    func aFileThatIsNotMarkdownDropsTheRenderedPage() async {
        let store = makeStore(.init(renderedMarkdownHTML: "<h1>old</h1>"))
        await store.send(.markdownRequested(content: Constants.markdown, isMarkdown: false)) {
            $0.renderedMarkdownHTML = ""
        }
    }

    #if os(macOS)
        @Test
        func compactJSONIsFormattedForReading() async throws {
            let formatted = try #require(PrettyText.format(Constants.compactJSON, kind: TestKind.json))
            let store = makeStore()
            await store.send(.prettyPrintRequested(text: Constants.compactJSON, kind: TestKind.json))
            await store.receive(\.prettyPrinted) {
                $0.pretty = .init(source: Constants.compactJSON, text: formatted)
            }
            #expect(store.state.pretty?.text != Constants.compactJSON)
        }
    #endif
}
