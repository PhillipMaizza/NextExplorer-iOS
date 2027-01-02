import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineSelectionFeatureTests {
    enum Constants {
        static let folderBytes: Int64 = 5000
        static let volumeBytes: Int64 = 16_000_000_000_000
    }

    typealias Store = TestStoreOf<OfflineSelectionFeature>

    let serverURL = URL(fileURLWithPath: "/")

    nonisolated func folder(_ name: String, path: String = "") -> FileItem {
        FileItem(name: name, path: path, dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }

    nonisolated func file(_ name: String, path: String = "", size: Int64 = 100) -> FileItem {
        FileItem(name: name, path: path, dateModified: MockDate.date, size: size, kind: TestKind.text)
    }

    nonisolated func listing(_ items: [FileItem], path: String = "") -> BrowseResult {
        BrowseResult(
            items: items,
            access: FileAccess(
                canRead: true,
                canWrite: true,
                canUpload: true,
                canDelete: true,
                canShare: false,
                canDownload: true
            ),
            path: path
        )
    }

    func makeStore(
        _ state: OfflineSelectionFeature.State? = nil,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> Store {
        TestStore(initialState: state ?? OfflineSelectionFeature.State(serverURL: serverURL)) {
            OfflineSelectionFeature()
        } withDependencies: {
            $0.filesClient.folderSizes = { _, _ in [:] }
            configure(&$0)
        }
    }

    @Test
    func searchNarrowsTheOpenFolderAndEndsWhenAnotherOpens() async {
        let docs = folder(TestFolder.docs)
        let note = file(TestFile.aText)
        let empty = listing([], path: docs.id)
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        state.items = [docs, note]
        let store = makeStore(state) { $0.filesClient.browse = { _, _ in empty } }

        await store.send(.searchQueryChanged(" \(TestFolder.docs.uppercased()) ")) {
            $0.searchQuery = " \(TestFolder.docs.uppercased()) "
        }
        #expect(store.state.shownItems == [docs])

        await store.send(.folderButtonTapped(docs)) {
            $0.navigationHistory = [""]
            $0.directoryPath = docs.id
            $0.phase = .loading
            $0.items = []
            $0.searchQuery = ""
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
        }
    }

    @Test
    func onAppearLoadsFoldersBeforeFiles() async {
        let docs = folder(TestFolder.docs)
        let note = file(TestFile.aText)
        let result = listing([note, docs])
        let store = makeStore { $0.filesClient.browse = { _, _ in result } }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = IdentifiedArray(uniqueElements: [docs, note])
            $0.locations = [docs]
        }
    }

    @Test("A listing that names one item twice shows it once")
    func aRepeatedItemIsListedOnce() async {
        let note = file(TestFile.aText)
        let result = listing([note, note])
        let store = makeStore { $0.filesClient.browse = { _, _ in result } }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = [note]
        }
    }

    @Test
    func retryAfterAFailedListingLoadsItAgain() async {
        let attempts = LockIsolated(0)
        let result = listing([])
        let store = makeStore {
            $0.filesClient.browse = { _, _ in
                if attempts.withValue({ $0 += 1; return $0 }) == 1 {
                    throw FilesClientError.offline
                }
                return result
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.failure) { $0.phase = .failed(L10n.Offline.selectionLoadFailed) }
        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) { $0.phase = .loaded }
    }

    @Test
    func listedFoldersShowTheirIndexedSizeBeforeAnySelection() async {
        let docs = folder(TestFolder.docs)
        let result = listing([docs])
        let store = makeStore {
            $0.filesClient.browse = { _, _ in result }
            $0.filesClient.folderSizes = { _, paths in
                Dictionary(uniqueKeysWithValues: paths.map { (
                    $0,
                    FolderSize(sizeBytes: Constants.folderBytes, isIndexed: true)
                ) })
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = [docs]
            $0.locations = [docs]
        }
        await store.receive(\.listedFolderSizesResponse) {
            $0.folderSizes[docs.id] = Constants.folderBytes
        }
        #expect(store.state.estimatedBytes == 0)
    }

    @Test
    func onAppearDoesNotReloadAScreenThatAlreadyLoaded() async {
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        state.phase = .loaded
        state.items = [file(TestFile.aText)]
        let store = makeStore(state)

        await store.send(.onAppear)
    }

    @Test
    func selectingAFileAddsItsOwnSizeToTheEstimate() async {
        let store = makeStore()
        let target = file(TestFile.aText, size: 250)

        await store.send(.selectionToggled(target)) {
            $0.selection[target.id] = target
        }
        #expect(store.state.estimatedBytes == 250)
        #expect(store.state.canConfirm)

        await store.send(.selectionToggled(target)) {
            $0.selection[target.id] = nil
        }
        #expect(store.state.estimatedBytes == 0)
        #expect(!store.state.canConfirm)
    }

    @Test
    func selectingAFolderFetchesItsRecursiveSizeForTheEstimate() async {
        let metadataPaths = LockIsolated<[String]>([])
        let store = makeStore {
            $0.filesClient.fetchUsage = { _, path in
                Issue.record("the estimate must not read the volume usage of \(path)")
                return StorageUsage(path: path, size: Constants.volumeBytes, free: 0, total: 0)
            }
            $0.filesClient.fetchMetadata = { _, path in
                metadataPaths.withValue { $0.append(path) }
                return Self.folderMetadata(path, totalSize: Constants.folderBytes)
            }
        }
        let docs = folder(TestFolder.docs)

        await store.send(.selectionToggled(docs)) {
            $0.selection[docs.id] = docs
            $0.estimatingPaths = [TestFolder.docs]
        }
        #expect(store.state.isEstimating)
        await store.receive(\.folderSizeResponse) {
            $0.estimatingPaths = []
            $0.folderSizes[TestFolder.docs] = 5000
        }
        #expect(store.state.estimatedBytes == 5000)
        #expect(metadataPaths.value == [TestFolder.docs])
    }

    @Test("A folder whose size is not known makes the estimate a minimum", arguments: [true, false])
    func aFolderWhoseSizeIsUnknownStopsCalculating(isAnswered: Bool) async {
        let store = makeStore { $0.filesClient.fetchMetadata = { _, path in
            guard isAnswered else { throw FilesClientError.server(statusCode: 500) }
            return FileMetadata(
                path: path, name: path, kind: FileItem.directoryKind, size: 0,
                dateModified: MockDate.date, dateCreated: MockDate.date
            )
        } }
        let docs = folder(TestFolder.docs)

        await store.send(.selectionToggled(docs)) {
            $0.selection[docs.id] = docs
            $0.estimatingPaths = [TestFolder.docs]
        }
        await store.receive(\.folderSizeResponse) { $0.estimatingPaths = [] }
        #expect(!store.state.isEstimating)
        #expect(store.state.estimatedBytes == 0)
        #expect(store.state.estimateText == L10n.Offline.selectionAtLeast(FileSizeFormat.string(0)))
        #expect(store.state.canConfirm)
    }

    @Test
    func deselectingAFolderWhileItsSizeIsPendingCancelsTheLookup() async {
        let store = makeStore {
            $0.filesClient.fetchMetadata = { _, path in
                try await suspendUntilCancelled()
                return Self.folderMetadata(path, totalSize: Constants.folderBytes)
            }
        }
        let docs = folder(TestFolder.docs)

        await store.send(.selectionToggled(docs)) {
            $0.selection[docs.id] = docs
            $0.estimatingPaths = [TestFolder.docs]
        }
        await store.send(.selectionToggled(docs)) {
            $0.selection[docs.id] = nil
            $0.estimatingPaths = []
        }
        await store.finish()
        #expect(store.state.folderSizes.isEmpty)
    }

    @Test
    func aSizeThatLandsAfterTheFolderWasDeselectedIsIgnored() async {
        let store = makeStore()
        let docs = folder(TestFolder.docs)

        await store.send(.folderSizeResponse(path: docs.id, .success(9000)))
        #expect(store.state.folderSizes.isEmpty)
        #expect(store.state.estimatedBytes == 0)
    }

    nonisolated static func folderMetadata(_ path: String, totalSize: Int64) -> FileMetadata {
        FileMetadata(
            path: path, name: path, kind: FileItem.directoryKind, size: 4096,
            dateModified: MockDate.date, dateCreated: MockDate.date,
            directory: FileMetadata.DirectorySummary(
                totalSize: totalSize,
                fileCount: 3,
                dirCount: 1,
                isTruncated: false
            )
        )
    }

    @Test
    func anAlreadyPinnedFileCannotBeSelectedOrReQueued() async {
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        let cached = file(TestFile.aText, size: 100)
        state.alreadyOfflineIDs = [cached.id]
        let store = makeStore(state)

        await store.send(.selectionToggled(cached))
        #expect(store.state.selection.isEmpty)
        #expect(store.state.estimatedBytes == 0)
    }

    @Test
    func loadMarksFilesAlreadyDownloadedForOffline() async {
        let cachedURL = URL(fileURLWithPath: TestPath.tmpAText)
        let first = file(TestFile.aText)
        let second = file(TestFile.bText)
        let result = listing([first, second])
        let store = makeStore {
            $0.filesClient.browse = { _, _ in result }
            $0.offlineFileStore = .inMemory(localURLs: [TestFile.aText: cachedURL])
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = IdentifiedArray(uniqueElements: [first, second])
            $0.alreadyOfflineIDs = [TestFile.aText]
        }
    }

    @Test
    func loadMarksPinnedFoldersAndTheirDescendantsAsDownloaded() async {
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true)])
        let inside = folder("Sub", path: TestFolder.docs)
        let outside = folder(TestFolder.capitalOther, path: TestFolder.docs2)
        let result = listing([inside, outside], path: TestFolder.docs)
        let store = makeStore {
            $0.filesClient.browse = { _, _ in result }
            $0.offlineFileStore = offline
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = IdentifiedArray(uniqueElements: [outside, inside])
            $0.alreadyOfflineIDs = ["Docs/Sub"]
            $0.locations = [outside, inside]
        }
    }

    @Test
    func loadMarksAPinnedRootFolderAsDownloaded() async {
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true)])
        let docs = folder(TestFolder.docs)
        let other = folder(TestFolder.capitalOther)
        let result = listing([docs, other])
        let store = makeStore {
            $0.filesClient.browse = { _, _ in result }
            $0.offlineFileStore = offline
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = IdentifiedArray(uniqueElements: [docs, other])
            $0.alreadyOfflineIDs = [TestFolder.docs]
            $0.locations = [docs, other]
        }
    }
}
