import ComposableArchitecture
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct HTMLPageFeatureTests {
    private enum Constants {
        static let page = "<p>hello</p>"
        static let pageWithAsset = #"<img src="logo.png">"#
    }

    @Test
    func aStagedPageIsWrittenToDiskAndHandedToTheWebView() async throws {
        let cacheKey = TestID.name()
        let rules = try #require(await LocalOnlyContentRules.compiled())
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(SessionScratchLocation.htmlPreview, isDirectory: true)
            .appendingPathComponent(cacheKey, isDirectory: true)
            .appendingPathComponent("index.html")
        let store = TestStore(initialState: HTMLPageFeature.State()) { HTMLPageFeature() }
        await store.send(.stageRequested(.init(cacheKey: cacheKey, html: Constants.page) { _ in nil }))
        await store.receive(\.staged) { $0.staged = .init(fileURL: fileURL, contentRules: rules) }
        #expect(try String(contentsOf: fileURL, encoding: .utf8) == Constants.page)
    }

    @Test
    func aCancelledStagingLeavesNothingStaged() async {
        let store = TestStore(initialState: HTMLPageFeature.State()) { HTMLPageFeature() }
        let request = HTMLPageFeature.Request(cacheKey: TestID.name(), html: Constants.pageWithAsset) { _ in
            for await _ in AsyncStream<Void> { _ in } {}
            return nil
        }
        let task = await store.send(.stageRequested(request))
        await task.cancel()
        await store.finish()
        #expect(store.state.staged == nil)
    }
}
