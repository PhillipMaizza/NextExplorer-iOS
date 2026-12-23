import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseBulkDeleteItemsTests {
    private let inFolder = [
        BrowseFixtures.folder("A", in: SampleName.documents),
        BrowseFixtures.file(TestFile.capitalBText, in: SampleName.documents),
    ]

    @Test("A bulk delete removes the items its confirmation showed, even when the selection changed since")
    func bulkDeleteRemovesWhatTheConfirmationShowed() async {
        var state = BrowseFixtures.state(SampleName.documents, items: inFolder, access: BrowseTestSupport.fullAccess)
        state.isSelecting = true
        state.selectedItemIDs = Set(inFolder.map(\.id))
        let deleted = LockIsolated<[Set<String>]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteImpact = { _, _ in DeleteImpact(shareCount: 0) }
            $0.filesClient.deleteItems = { _, items, _, _ in
                deleted.withValue { $0.append(Set(items.map(\.id))) }
                return DeleteOutcome()
            }
        }

        await store.send(.bulkDeleteButtonTapped)
        await store.receive(\.delete.deleteRequested) {
            $0.delete.phase = .confirming(.selection(inFolder), .checking)
        }
        await store.receive(\.delete.deleteImpactResponse.success) {
            $0.delete.phase = .confirming(.selection(inFolder), .loaded(DeleteImpact(shareCount: 0)))
        }
        await store.send(.itemSelectionToggled(inFolder[1].id)) { $0.selectedItemIDs = [inFolder[0].id] }
        #expect(store.state.bulkDeleteItems == inFolder)
        await store.send(.bulkDeleteConfirmed(permanent: false))
        await store.receive(\.delete.bulkDeleteConfirmed) {
            $0.isBulkActionInFlight = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.bulkAction)
            $0.delete.bulkDeleteProgress = 0
        }
        await store.receive(\.delete.bulkDeleteResponse.success) {
            $0.isBulkActionInFlight = false
            $0.delete.inFlight.remove(.bulkAction)
            $0.delete.bulkDeleteProgress = nil
        }
        await store.receive(\.delete.delegate.bulkDeleted) {
            $0.items = []
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(deleted.value == [Set(inFolder.map(\.id))])
    }
}
