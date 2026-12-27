import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ItemInspectorFeatureTests {
    private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs, size: TestFile.byteCount)
    private let photos = BrowseFixtures.folder(SampleName.photos, in: TestFolder.docs)
    private let hit = SearchResultItem(
        name: SampleName.reportPDF,
        path: TestFolder.docs,
        kind: SearchResultItem.fileKind
    )

    private func state() -> ItemInspectorFeature.State {
        ItemInspectorFeature.State(serverURL: BrowseTestSupport.serverURL, screen: .folder(TestFolder.docs))
    }

    private func metadata(of item: FileItem, size: Int64) -> FileMetadata {
        FileMetadata(
            path: item.id,
            name: item.name,
            kind: item.kind,
            size: size,
            dateModified: MockDate.date,
            dateCreated: MockDate.date
        )
    }

    @Test("Info on a search hit, once the screen marks it, takes the server's size")
    func infoOnASearchHitFollowsTheServerSize() async {
        let fresh = metadata(of: report, size: TestFile.byteCount + 1)
        let gate = AsyncGate()
        let store = TestStore(initialState: state()) { ItemInspectorFeature() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in
                try await gate.wait()
                return fresh
            }
        }

        await store.send(.infoButtonTapped(report)) {
            $0.infoItem = report
            $0.infoPhase = .loading
        }
        await store.receive(\.delegate.tapped)
        await store.send(.sourceSet(.search(hit))) {
            $0.infoSource = .search(hit)
        }
        gate.open()
        await store.receive(\.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = fresh
            $0.infoItem = report.changing(dateModified: fresh.dateModified, size: fresh.size)
        }
    }

    @Test("Info the screen marks as the preview's is cleared by closing")
    func infoOverAPreviewThenClosed() async {
        let gate = AsyncGate()
        let store = TestStore(initialState: state()) { ItemInspectorFeature() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in
                try await gate.wait()
                throw FilesClientError.offline
            }
        }

        await store.send(.infoLoadRequested(report, settle: nil)) {
            $0.infoItem = report
            $0.infoPhase = .loading
        }
        await store.receive(\.delegate.loadStarted)
        await store.send(.sourceSet(.preview)) {
            $0.infoSource = .preview
        }
        gate.open()
        await store.receive(\.infoMetadataResponse.failure) {
            $0.infoPhase = .failed(FilesClientError.offline.userMessage)
        }
        await store.send(.infoDismissed) {
            $0.infoItem = nil
            $0.infoPhase = .idle
            $0.infoSource = .browse
        }
    }

    @Test("Retry in the info sheet loads the shown item again, and does nothing once it is closed")
    func retryLoadsTheShownItemAgain() async {
        let loaded = metadata(of: report, size: report.size)
        var initial = state()
        initial.infoItem = report
        initial.infoPhase = .failed(FilesClientError.offline.userMessage)
        let store = TestStore(initialState: initial) { ItemInspectorFeature() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in loaded }
        }

        await store.send(.infoRetryButtonTapped) { $0.infoPhase = .loading }
        await store.receive(\.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = loaded
            $0.infoItem = report.changing(dateModified: loaded.dateModified, size: loaded.size)
        }

        let closed = TestStore(initialState: state()) { ItemInspectorFeature() }
        await closed.send(.infoRetryButtonTapped)
    }

    @Test("A disk usage of all zeros, as a denied path answers, is not kept")
    func aDeniedUsageIsDropped() async {
        var initial = state()
        initial.infoItem = photos
        initial.infoUsage = StorageUsage(path: photos.id, size: 30, free: 70, total: 100)
        let store = TestStore(initialState: initial) { ItemInspectorFeature() }

        await store.send(.infoUsageResponse(.success(StorageUsage(path: photos.id, size: 0, free: 0, total: 0)))) {
            $0.infoUsage = nil
        }
    }

    @Test("The selection panel replaces the item shown, the search panel and a hit load their own source")
    func selectionAndSearchSources() async {
        var initial = state()
        initial.infoItem = photos
        initial.infoPhase = .loaded
        let store = TestStore(initialState: initial) { ItemInspectorFeature() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.selectionInfoShown) {
            $0.infoItem = nil
            $0.infoPhase = .idle
            $0.infoSource = .selection
        }
        await store.send(.searchPanelOpened) {
            $0.infoSource = .search(nil)
        }
        await store.send(.searchResultInspected(hit)) {
            $0.infoItem = hit.actionItem
            $0.infoPhase = .loading
            $0.infoSource = .search(hit)
        }
        await store.receive(\.infoMetadataResponse.failure) {
            $0.infoPhase = .failed(FilesClientError.offline.userMessage)
        }
    }

    @Test("A removed item closes the inspector only while it is the one shown")
    func aRemovedItemClosesOnlyTheInspectorShowingIt() async {
        var initial = state()
        initial.infoItem = report
        initial.infoPhase = .loaded
        let store = TestStore(initialState: initial) { ItemInspectorFeature() }

        await store.send(.infoItemRemoved(photos.id))
        await store.send(.infoItemRemoved(report.id)) {
            $0.infoItem = nil
            $0.infoPhase = .idle
        }
    }

    @Test("Info in Favorites and at the root of Browse load side by side, and neither cancels the other")
    func favoritesAndTheBrowseRootLoadSideBySide() async {
        let fresh = metadata(of: report, size: report.size)
        let gate = AsyncGate()
        let store = TestStore(initialState: InspectorPair.State()) { InspectorPair() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in
                try await gate.wait()
                return fresh
            }
        }

        await store.send(.favorites(.infoLoadRequested(report, settle: nil))) {
            $0.favorites.infoItem = report
            $0.favorites.infoPhase = .loading
        }
        await store.receive(\.favorites.delegate.loadStarted)
        await store.send(.root(.infoDismissed))
        gate.open()
        await store.receive(\.favorites.infoMetadataResponse.success) {
            $0.favorites.infoPhase = .loaded
            $0.favorites.infoMetadata = fresh
        }
    }
}

@Reducer
private struct InspectorPair {
    struct State: Equatable {
        var root = ItemInspectorFeature.State(serverURL: BrowseTestSupport.serverURL, screen: .folder(""))
        var favorites = ItemInspectorFeature.State(serverURL: BrowseTestSupport.serverURL, screen: .favorites)
    }

    enum Action {
        case root(ItemInspectorFeature.Action)
        case favorites(ItemInspectorFeature.Action)
    }

    var body: some ReducerOf<Self> {
        Scope(state: \.root, action: \.root) { ItemInspectorFeature() }
        Scope(state: \.favorites, action: \.favorites) { ItemInspectorFeature() }
    }
}
