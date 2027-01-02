import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesInfoTests: FavoritesTestSupport {
    private let documents = FileItem(
        name: SampleName.documents,
        path: "",
        dateModified: MockDate.date,
        size: 0,
        kind: FileItem.directoryKind
    )
    private let photos = FileItem(
        name: SampleName.photos,
        path: "",
        dateModified: MockDate.date,
        size: 0,
        kind: FileItem.directoryKind
    )
    private let usage = StorageUsage(path: SampleName.documents, size: 40, free: 60, total: 100)

    private nonisolated func metadata(of path: String) -> FileMetadata {
        FileMetadata(
            path: path,
            name: path,
            kind: FileItem.directoryKind,
            size: 0,
            dateModified: MockDate.date,
            dateCreated: MockDate.date
        )
    }

    private func store(
        _ state: FavoritesFeature.State,
        usageGate: AsyncGate = AsyncGate(),
        metadata: @escaping @Sendable (String) throws -> FileMetadata
    ) -> TestStoreOf<FavoritesFeature> {
        let usage = usage
        return TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.fetchMetadata = { _, path in try metadata(path) }
            $0.filesClient.fetchUsage = { _, _ in
                try await usageGate.wait()
                return usage
            }
            $0.filesClient.removeFavorite = { _, _ in }
        }
    }

    private func state(selecting ids: Set<Favorite.ID> = []) -> FavoritesFeature.State {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.favorites = [
            makeFavorite(id: "1", path: SampleName.documents),
            makeFavorite(id: "2", path: SampleName.photos, position: 1),
        ]
        state.syncSearchPaths()
        state.tableSelection = ids
        return state
    }

    @Test("Get Info on a favorite loads its folder's details and disk, and again closes it")
    func getInfoLoadsTheFolderAndClosesAgain() async {
        let usageGate = AsyncGate()
        let store = store(state(selecting: ["1"]), usageGate: usageGate) { metadata(of: $0) }

        await store.send(.infoSelectionButtonTapped)
        await store.receive(\.inspector.infoLoadRequested) {
            $0.inspector.infoItem = documents
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.loadStarted)
        await store.receive(\.inspector.infoMetadataResponse) {
            $0.inspector.infoPhase = .loaded
            $0.inspector.infoMetadata = metadata(of: SampleName.documents)
        }
        usageGate.open()
        await store.receive(\.inspector.infoUsageResponse) {
            $0.inspector.infoUsage = usage
        }
        await store.send(.infoSelectionButtonTapped)
        await store.receive(\.inspector.infoDismissed) {
            $0.inspector.infoItem = nil
            $0.inspector.infoMetadata = nil
            $0.inspector.infoUsage = nil
            $0.inspector.infoPhase = .idle
        }
    }

    @Test("Get Info opens nothing without exactly one selected favorite")
    func getInfoNeedsOneSelectedFavorite() async {
        await store(state()) { metadata(of: $0) }.send(.infoSelectionButtonTapped)
        await store(state(selecting: ["1", "2"])) { metadata(of: $0) }.send(.infoSelectionButtonTapped)
    }

    @Test("A failed load shows the error, with no disk figures kept")
    func aFailedLoadShowsTheError() async {
        let usageGate = AsyncGate()
        let store = store(state()) { _ in throw FilesClientError.offline }
        store.dependencies.filesClient.fetchUsage = { _, _ in
            try await usageGate.wait()
            throw FilesClientError.offline
        }

        await store.send(.infoButtonTapped(makeFavorite(id: "1", path: SampleName.documents)))
        await store.receive(\.inspector.infoLoadRequested) {
            $0.inspector.infoItem = documents
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.loadStarted)
        await store.receive(\.inspector.infoMetadataResponse) {
            $0.inspector.infoPhase = .failed(FilesClientError.offline.userMessage)
        }
        usageGate.open()
        await store.receive(\.inspector.infoUsageResponse)
    }

    @Test("Removing the favorite the inspector shows, in bulk, closes the inspector")
    func bulkRemoveClosesTheInspectorOfARemovedFavorite() async {
        var initial = state(selecting: ["1"])
        initial.inspector.infoItem = documents
        initial.inspector.infoPhase = .loaded
        initial.isSelecting = true
        let store = store(initial) { metadata(of: $0) }

        let remaining = makeFavorite(id: "2", path: SampleName.photos, position: 1)
        await store.send(.bulkRemoveResponse(removedPaths: [SampleName.documents], attempted: 1)) {
            $0.favorites = [remaining]
            $0.isSelecting = false
            $0.selectedFavoriteIDs = []
        }
        await receiveRemoval(store, of: [SampleName.documents], leaving: [remaining])
        await store.receive(\.inspector.infoDismissed) {
            $0.inspector.infoItem = nil
            $0.inspector.infoPhase = .idle
        }
    }

    @Test("The open inspector follows a new single selection and ignores a multiple one")
    func theOpenInspectorFollowsTheSelection() async {
        var initial = state(selecting: ["1"])
        initial.inspector.infoItem = documents
        initial.inspector.infoMetadata = metadata(of: SampleName.documents)
        initial.inspector.infoPhase = .loaded
        let usageGate = AsyncGate()
        let store = store(initial, usageGate: usageGate) { metadata(of: $0) }

        await store.send(.tableSelectionChanged(["1", "2"])) {
            $0.tableSelection = ["1", "2"]
        }
        await store.send(.tableSelectionChanged(["2"])) {
            $0.tableSelection = ["2"]
        }
        await store.receive(\.inspector.infoLoadRequested) {
            $0.inspector.infoItem = photos
            $0.inspector.infoMetadata = nil
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.loadStarted)
        await store.receive(\.inspector.infoMetadataResponse) {
            $0.inspector.infoPhase = .loaded
            $0.inspector.infoMetadata = metadata(of: SampleName.photos)
        }
        usageGate.open()
        await store.receive(\.inspector.infoUsageResponse) {
            $0.inspector.infoUsage = usage
        }
    }

    @Test("Removing the favorite the inspector shows closes it")
    func removingTheShownFavoriteClosesTheInspector() async {
        let favorite = makeFavorite(id: "1", path: SampleName.documents)
        var initial = state(selecting: ["1"])
        initial.inspector.infoItem = documents
        initial.inspector.infoMetadata = metadata(of: SampleName.documents)
        initial.inspector.infoPhase = .loaded
        let store = store(initial) { metadata(of: $0) }

        await store.send(.removeButtonTapped(favorite)) { $0.removingIDs = [favorite.id] }
        await store.receive(\.removeResponse) {
            $0.removingIDs = []
            $0.favorites.remove(id: favorite.id)
        }
        await store.receive(\.search.favoritesChanged) { $0.search.favoritePaths = [SampleName.photos] }
        await store.receive(.delegate(.tab(.favoritesRemoved(paths: [SampleName.documents]))))
        await store.receive(\.inspector.infoDismissed) {
            $0.inspector.infoItem = nil
            $0.inspector.infoMetadata = nil
            $0.inspector.infoPhase = .idle
        }
    }
}
