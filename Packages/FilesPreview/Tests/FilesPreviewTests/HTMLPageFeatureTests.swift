import ComposableArchitecture
import FilesClient
@testable import FilesPreview
import FilesTextViewer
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
    func aStagedPageIsHandedToTheWebView() async throws {
        let cacheKey = TestID.name()
        let rules = try #require(await LocalOnlyContentRules.compiled())
        let fileURL = TestHost.serverURL.appendingPathComponent(TestFile.indexHTML)
        let staged = LockIsolated<[String]>([])
        let store = TestStore(initialState: HTMLPageFeature.State()) {
            HTMLPageFeature()
        } withDependencies: {
            $0.htmlStaging.stage = { key, html, _ in
                staged.withValue { $0 = [key, html] }
                return fileURL
            }
        }
        await store.send(.stageRequested(.init(cacheKey: cacheKey, html: Constants.page) { _ in nil }))
        await store.receive(\.staged) { $0.phase = .staged(.init(fileURL: fileURL, contentRules: rules)) }
        #expect(staged.value == [cacheKey, Constants.page])
    }

    @Test
    func aPageThatCannotBeStagedShowsAFailure() async {
        let store = TestStore(initialState: HTMLPageFeature.State()) {
            HTMLPageFeature()
        } withDependencies: {
            $0.htmlStaging.stage = { _, _, _ in nil }
        }
        await store.send(.stageRequested(.init(cacheKey: TestID.name(), html: Constants.page) { _ in nil }))
        await store.receive(\.stagingFailed) { $0.phase = .failed }
    }

    @Test
    func aCancelledStagingLeavesNothingStaged() async {
        let store = TestStore(initialState: HTMLPageFeature.State()) {
            HTMLPageFeature()
        } withDependencies: {
            $0.htmlStaging.stage = { _, _, resolveAsset in
                _ = await resolveAsset(TestFile.logo)
                return nil
            }
        }
        let request = HTMLPageFeature.Request(cacheKey: TestID.name(), html: Constants.pageWithAsset) { _ in
            for await _ in (AsyncStream<Void> { _ in }) {}
            return nil
        }
        let task = await store.send(.stageRequested(request))
        await task.cancel()
        await store.finish()
        #expect(store.state.phase == .staging)
    }
}
