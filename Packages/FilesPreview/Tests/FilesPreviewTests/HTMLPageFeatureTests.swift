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

    @Test("Two accounts opening the same path each get their own page, without the other's pictures")
    func stagedPagesAreKeptPerAccount() async throws {
        let cacheKey = TestID.name()
        let asset = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        try Data(TestUser.alice.utf8).write(to: asset)
        defer { try? FileManager.default.removeItem(at: asset) }
        let stage = HTMLStagingClient.liveValue.stage

        let alice = try #require(await CacheAccountScope.withPinned(TestAccountID.alice) {
            await stage(cacheKey, Constants.pageWithAsset) { _ in asset }
        })
        let bob = try #require(await CacheAccountScope.withPinned(TestAccountID.bob) {
            await stage(cacheKey, Constants.pageWithAsset) { _ in nil }
        })
        let folders = [alice, bob].map { $0.deletingLastPathComponent() }
        defer { folders.forEach { try? FileManager.default.removeItem(at: $0) } }

        let pictures = folders.map { $0.appendingPathComponent(TestFile.logo) }
        #expect(try Data(contentsOf: pictures[0]) == Data(TestUser.alice.utf8))
        #expect(!FileManager.default.fileExists(atPath: pictures[1].path))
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
