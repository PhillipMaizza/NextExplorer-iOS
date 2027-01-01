import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSupport
import Foundation
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct LocalStorageFeatureTests {
    private let scope = "account-a"

    private nonisolated static func download(_ name: String, size: Int64) -> LocalDownload {
        LocalDownload(
            url: URL(fileURLWithPath: "/tmp/\(name)"),
            fileName: name,
            size: size,
            modifiedDate: MockDate.date
        )
    }

    private func makeStore(
        removeAllDownloadsPhase: ConfirmPhase = .idle,
        clearCachePhase: ConfirmPhase = .idle,
        configure: @escaping (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<LocalStorageFeature> {
        let state = LocalStorageFeature.State(
            hasDownloads: true,
            downloadsSize: 0,
            cacheSize: 0,
            removeAllDownloadsPhase: removeAllDownloadsPhase,
            clearCachePhase: clearCachePhase
        )
        state.$downloadScope.withLock { $0 = scope }
        return TestStore(initialState: state) {
            LocalStorageFeature()
        } withDependencies: {
            $0.cacheScope.current = { [scope] in scope }
            configure(&$0)
        }
    }

    @Test
    func appearingReadsTheDownloadsThenTheCacheSize() async {
        let listed = LockIsolated<[String]>([])
        let store = makeStore {
            $0.localDownloadStore.list = { scope in
                listed.withValue { $0.append(scope) }
                return [Self.download(TestFile.aPDF, size: 10), Self.download(TestFile.bPhoto, size: 20)]
            }
            $0.previewCacheStore.size = { _ in 1000 }
            $0.directoryCacheStore = .inMemory()
            $0.directoryCacheStore.totalSizeBytes = { 100 }
            $0.jsonCacheStore = .inMemory()
            $0.jsonCacheStore.totalSizeBytes = { 10 }
            $0.localThumbnailStore.totalSizeBytes = { 1 }
        }

        await store.send(.appeared)
        await store.receive(\.hasDownloadsResponse)
        await store.receive(\.downloadsSizeResponse) { $0.downloadsSize = 30 }
        await store.receive(\.cacheSizeResponse) { $0.cacheSize = 1111 }

        #expect(listed.value == [scope])
    }

    @Test
    func appearingWithAnUnreadableDownloadsFolderShowsNoDownloads() async {
        let store = makeStore {
            $0.localDownloadStore.list = { _ in throw FilesClientError.offline }
            $0.previewCacheStore.size = { _ in 0 }
            $0.directoryCacheStore = .inMemory()
            $0.jsonCacheStore = .inMemory()
            $0.localThumbnailStore.totalSizeBytes = { 0 }
        }

        await store.send(.appeared)
        await store.receive(\.hasDownloadsResponse) { $0.hasDownloads = false }
        await store.receive(\.downloadsSizeResponse)
        await store.receive(\.cacheSizeResponse)
    }

    @Test
    func theResponsesFillInTheSizes() async {
        let store = makeStore()

        await store.send(.hasDownloadsResponse(false, epoch: 0)) { $0.hasDownloads = false }
        await store.send(.downloadsSizeResponse(5, epoch: 0)) { $0.downloadsSize = 5 }
        await store.send(.cacheSizeResponse(7, epoch: 0)) { $0.cacheSize = 7 }
    }

    @Test
    func removingAllDownloadsAsksFirstAndCanBeCancelled() async {
        let store = makeStore()

        await store.send(.removeAllDownloadsButtonTapped) { $0.removeAllDownloadsPhase = .confirming }
        await store.send(.removeAllDownloadsCancelled) { $0.removeAllDownloadsPhase = .idle }
    }

    @Test
    func confirmingDeletesEveryDownloadOfThisAccountAndTellsTheParent() async {
        let listed = LockIsolated<[String]>([])
        let deleted = LockIsolated<[URL]>([])
        let store = makeStore(removeAllDownloadsPhase: .confirming) {
            $0.localDownloadStore.list = { scope in
                listed.withValue { $0.append(scope) }
                return [Self.download(TestFile.aPDF, size: 10), Self.download(TestFile.bPhoto, size: 20)]
                    .filter { !deleted.value.contains($0.url) }
            }
            $0.localDownloadStore.delete = { url in deleted.withValue { $0.append(url) } }
        }

        await store.send(.removeAllDownloadsConfirmed) {
            $0.removeAllDownloadsPhase = .running
            $0.downloadsEpoch = 1
        }
        await store.receive(\.removeAllDownloadsResponse) {
            $0.removeAllDownloadsPhase = .idle
            $0.hasDownloads = false
            $0.downloadsSize = 0
        }
        await store.receive(\.delegate, .allDownloadsRemoved)

        #expect(listed.value == [scope, scope])
        #expect(deleted.value == [URL(fileURLWithPath: TestPath.tmpAPDF), URL(fileURLWithPath: TestPath.tmpBPhoto)])
    }

    @Test
    func aDownloadThatCannotBeDeletedStaysListedAndDoesNotStopTheRest() async {
        let attempted = LockIsolated<[URL]>([])
        let store = makeStore(removeAllDownloadsPhase: .confirming) {
            $0.localDownloadStore.list = { _ in
                [Self.download(TestFile.aPDF, size: 10), Self.download(TestFile.bPhoto, size: 20)]
                    .filter { $0.fileName == TestFile.aPDF || !attempted.value.contains($0.url) }
            }
            $0.localDownloadStore.delete = { url in
                attempted.withValue { $0.append(url) }
                if url.lastPathComponent == TestFile.aPDF {
                    throw FilesClientError.offline
                }
            }
        }

        await store.send(.removeAllDownloadsConfirmed) {
            $0.removeAllDownloadsPhase = .running
            $0.downloadsEpoch = 1
        }
        await store.receive(\.removeAllDownloadsResponse) {
            $0.removeAllDownloadsPhase = .idle
            $0.downloadsSize = 10
        }
        await store.receive(\.delegate, .allDownloadsRemoved)

        #expect(attempted.value.count == 2)
    }

    @Test
    func removingWithAnUnreadableFolderStillFinishes() async {
        let store = makeStore(removeAllDownloadsPhase: .confirming) {
            $0.localDownloadStore.list = { _ in throw FilesClientError.offline }
        }

        await store.send(.removeAllDownloadsConfirmed) {
            $0.removeAllDownloadsPhase = .running
            $0.downloadsEpoch = 1
        }
        await store.receive(\.removeAllDownloadsResponse) {
            $0.removeAllDownloadsPhase = .idle
            $0.hasDownloads = false
        }
        await store.receive(\.delegate, .allDownloadsRemoved)
    }

    @Test
    func clearingTheCacheAsksFirstAndCanBeCancelled() async {
        let store = makeStore()

        await store.send(.clearCacheButtonTapped) { $0.clearCachePhase = .confirming }
        await store.send(.clearCacheCancelled) { $0.clearCachePhase = .idle }
    }

    @Test
    func confirmingClearsOnlyTheActiveAccountAndResetsTheSize() async {
        let previewClears = LockIsolated<[String]>([])
        let thumbnailClears = LockIsolated<[String]>([])
        let store = makeStore(clearCachePhase: .confirming) {
            $0.localThumbnailStore.clearScope = { scope in thumbnailClears.withValue { $0.append(scope) } }
            $0.previewCacheStore.clearAccount = { scope in previewClears.withValue { $0.append(scope) } }
        }
        await store.send(.cacheSizeResponse(4096, epoch: 0)) { $0.cacheSize = 4096 }

        await store.send(.clearCacheConfirmed) {
            $0.clearCachePhase = .running
            $0.cacheEpoch = 1
        }
        await store.receive(\.clearCacheResponse) {
            $0.clearCachePhase = .idle
            $0.cacheSize = 0
        }

        #expect(previewClears.value == [scope])
        #expect(thumbnailClears.value == [scope])
    }

    @Test
    func aCacheSizeReadFromBeforeTheClearNeverBringsTheOldSizeBack() async {
        let store = makeStore(clearCachePhase: .confirming) {
            $0.previewCacheStore.clearAccount = { _ in }
        }
        await store.send(.cacheSizeResponse(4096, epoch: 0)) { $0.cacheSize = 4096 }
        await store.send(.clearCacheConfirmed) {
            $0.clearCachePhase = .running
            $0.cacheEpoch = 1
        }
        await store.receive(\.clearCacheResponse) {
            $0.clearCachePhase = .idle
            $0.cacheSize = 0
        }

        await store.send(.cacheSizeResponse(4096, epoch: 0))
        await store.send(.cacheSizeResponse(512, epoch: 1)) { $0.cacheSize = 512 }
    }

    @Test
    func aDownloadsReadFromBeforeTheRemovalNeverBringsTheOldFilesBack() async {
        let store = makeStore(removeAllDownloadsPhase: .confirming) {
            $0.localDownloadStore.list = { _ in [] }
        }
        await store.send(.removeAllDownloadsConfirmed) {
            $0.removeAllDownloadsPhase = .running
            $0.downloadsEpoch = 1
        }
        await store.receive(\.removeAllDownloadsResponse) {
            $0.removeAllDownloadsPhase = .idle
            $0.hasDownloads = false
        }
        await store.receive(\.delegate, .allDownloadsRemoved)

        await store.send(.hasDownloadsResponse(true, epoch: 0))
        await store.send(.downloadsSizeResponse(30, epoch: 0))
        await store.send(.downloadsSizeResponse(5, epoch: 1)) { $0.downloadsSize = 5 }
    }

    @Test(
        "A confirmed removal when nothing is being confirmed deletes nothing",
        arguments: [ConfirmPhase.idle, .running]
    )
    func aStrayRemovalConfirmationDoesNothing(phase: ConfirmPhase) async {
        let store = makeStore(removeAllDownloadsPhase: phase) {
            $0.localDownloadStore.list = { _ in
                Issue.record("a stray confirmation listed the downloads")
                return []
            }
            $0.localDownloadStore.delete = { _ in Issue.record("a stray confirmation deleted a download") }
        }

        await store.send(.removeAllDownloadsConfirmed)
    }

    @Test(
        "A confirmed cache clear when nothing is being confirmed clears nothing",
        arguments: [ConfirmPhase.idle, .running]
    )
    func aStrayCacheClearConfirmationDoesNothing(phase: ConfirmPhase) async {
        let store = makeStore(clearCachePhase: phase) {
            $0.localThumbnailStore.clearScope = { _ in Issue.record("a stray confirmation cleared the thumbnails") }
            $0.previewCacheStore.clearAccount = { _ in Issue.record("a stray confirmation cleared the previews") }
        }

        await store.send(.clearCacheConfirmed)
    }

    @Test
    func theCacheSizeCountsThePreviewsTheSavedCopiesAndTheSeededThumbnails() {
        var uploadThumbnails = LocalThumbnailStore.testValue
        uploadThumbnails.totalSizeBytes = { 512 }
        var directories = DirectoryCacheStore.inMemory()
        directories.totalSizeBytes = { 64 }
        var lists = JSONCacheStore.inMemory()
        lists.totalSizeBytes = { 8 }

        let size = LocalStorageFeature.cacheSizeBytes(
            scope: scope,
            preview: PreviewCacheStore(size: { _ in 1024 }, clear: {}, clearAccount: { _ in }),
            directories: directories,
            lists: lists,
            uploadThumbnails: uploadThumbnails
        )

        #expect(size == 1024 + 512 + 64 + 8)
    }
}
