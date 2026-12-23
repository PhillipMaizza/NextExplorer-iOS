import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesPreview
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct LocalCopyAndMediaSourcesTests {
    private let serverURL = URL(string: TestHost.serverURLString)!
    private let clip = FileItem(
        name: "clip.webm", path: SampleName.documents, dateModified: MockDate.date, size: 2048, kind: TestKind.webm
    )

    @Test
    func theDownloadedCopyIsReported() async {
        let file = URL(fileURLWithPath: "/tmp/\(TestID.name()).webm")
        let store = TestStore(initialState: LocalCopyFeature.State()) {
            LocalCopyFeature()
        } withDependencies: {
            $0.filesClient.previewFile = { _, _ in file }
        }
        await store.send(.downloadRequested(clip, serverURL: serverURL))
        await store.receive(\.downloaded) { $0.phase = .ready(file) }
        #expect(store.state.readyURL == file)
    }

    @Test
    func aFailedDownloadOffersRetryWhichDownloadsAgain() async {
        let file = URL(fileURLWithPath: "/tmp/\(TestID.name()).webm")
        let attempts = LockIsolated(0)
        let store = TestStore(initialState: LocalCopyFeature.State()) {
            LocalCopyFeature()
        } withDependencies: {
            $0.filesClient.previewFile = { _, _ in
                if attempts.withValue({ value -> Int in
                    value += 1
                    return value
                }) == 1 {
                    throw FilesClientError.network(TestFailure.down)
                }
                return file
            }
        }
        await store.send(.downloadRequested(clip, serverURL: serverURL))
        await store
            .receive(\.downloadFailed) { $0.phase = .failed(FilesClientError.network(TestFailure.down).userMessage) }
        await store.send(.retryButtonTapped) {
            $0.phase = .downloading
            $0.attempt = 1
        }
        await store.send(.downloadRequested(clip, serverURL: serverURL))
        await store.receive(\.downloaded) { $0.phase = .ready(file) }
    }

    @Test
    func aFailedPageDoesNotDownloadUntilRetried() async {
        let store = TestStore(initialState: LocalCopyFeature.State(phase: .failed("x"))) {
            LocalCopyFeature()
        } withDependencies: {
            $0.filesClient.previewFile = { _, _ in throw FilesClientError.sessionExpired }
        }
        await store.send(.downloadRequested(clip, serverURL: serverURL))
    }

    private func expectedSources(verified: URL?, unverified: URL?) -> MediaSources {
        withDependencies {
            $0.offlineFileStore.localURL = { _ in verified }
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in unverified }
        } operation: {
            @Dependency(\.offlineFileStore) var offlineFileStore
            return MediaSources(item: clip, serverURL: serverURL, shouldPreferOffline: true, store: offlineFileStore)
        }
    }

    @Test
    func aCompleteKeptCopyPlaysLocallyWhenPreferred() async {
        let kept = URL(fileURLWithPath: "/tmp/\(TestID.name()).webm")
        let expected = expectedSources(verified: kept, unverified: kept)
        #expect(expected.playback == kept)
        #expect(expected.offlineFallback == nil)
        let store = TestStore(initialState: MediaSourcesFeature.State()) {
            MediaSourcesFeature()
        } withDependencies: {
            $0.offlineFileStore.localURL = { _ in kept }
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in kept }
        }
        await store.send(.lookupRequested(.init(item: clip, serverURL: serverURL, shouldPreferOffline: true)))
        await store.receive(\.sourcesFound) { $0.sources = expected }
    }

    @Test
    func anUnverifiedKeptCopyIsOnlyTheFallbackForTheStream() async {
        let kept = URL(fileURLWithPath: "/tmp/\(TestID.name()).webm")
        let expected = expectedSources(verified: nil, unverified: kept)
        #expect(expected.playback == FilesClient.previewURL(serverURL: serverURL, item: clip))
        #expect(expected.offlineFallback == kept)
        let store = TestStore(initialState: MediaSourcesFeature.State()) {
            MediaSourcesFeature()
        } withDependencies: {
            $0.offlineFileStore.localURL = { _ in nil }
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in kept }
        }
        await store.send(.lookupRequested(.init(item: clip, serverURL: serverURL, shouldPreferOffline: true)))
        await store.receive(\.sourcesFound) { $0.sources = expected }
    }
}
