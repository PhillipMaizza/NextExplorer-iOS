import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseInspectorFeatureTests {
    private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs, size: TestFile.byteCount)
    private let photos = BrowseFixtures.folder(SampleName.photos, in: TestFolder.docs)
    private let hit = SearchResultItem(
        name: SampleName.reportPDF,
        path: TestFolder.docs,
        kind: SearchResultItem.fileKind
    )

    private func state(searchHits: IdentifiedArrayOf<SearchResultItem>? = nil) -> BrowseInspectorFeature.State {
        BrowseInspectorFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            directoryPath: TestFolder.docs,
            searchHits: searchHits
        )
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

    @Test("Info on a search hit marks it as the search's and takes the server's size")
    func infoOnASearchHitFollowsTheServerSize() async {
        let fresh = metadata(of: report, size: TestFile.byteCount + 1)
        let initial = state(searchHits: [hit])
        let store = TestStore(initialState: initial) { BrowseInspectorFeature() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in fresh }
        }

        await store.send(.infoTapped(report)) {
            $0.infoItem = report
            $0.infoPhase = .loading
            $0.infoSource = .search(hit)
        }
        await store.receive(\.infoMetadataResponse.success) {
            $0.infoPhase = .loaded
            $0.infoMetadata = fresh
            $0.infoItem = report.changing(dateModified: fresh.dateModified, size: fresh.size)
        }
    }

    @Test("Info opened over a preview belongs to the preview, and closing clears everything")
    func infoOverAPreviewThenClosed() async {
        var initial = state()
        initial.hasPreview = true
        let store = TestStore(initialState: initial) { BrowseInspectorFeature() } withDependencies: {
            $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.infoTapped(report)) {
            $0.infoItem = report
            $0.infoPhase = .loading
            $0.infoSource = .preview
        }
        await store.receive(\.infoMetadataResponse.failure) {
            $0.infoPhase = .failed(FilesClientError.offline.userMessage)
        }
        await store.send(.infoDismissed) {
            $0.infoItem = nil
            $0.infoPhase = .idle
            $0.infoSource = .browse
        }
    }

    @Test("A disk usage of all zeros, as a denied path answers, is not kept")
    func aDeniedUsageIsDropped() async {
        var initial = state()
        initial.infoItem = photos
        initial.infoUsage = StorageUsage(path: photos.id, size: 30, free: 70, total: 100)
        let store = TestStore(initialState: initial) { BrowseInspectorFeature() }

        await store.send(.infoUsageResponse(.success(StorageUsage(path: photos.id, size: 0, free: 0, total: 0)))) {
            $0.infoUsage = nil
        }
    }
}
