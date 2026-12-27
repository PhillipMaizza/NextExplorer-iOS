import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseSelectionTests {
    private let folder = BrowseFixtures.folder("A")
    private let file = BrowseFixtures.file(TestFile.capitalBText)

    private func selectingState(selected: Set<String> = []) -> BrowseFeature.State {
        var state = BrowseFixtures.state(items: [folder, file])
        state.isSelecting = true
        state.selectedItemIDs = selected
        return state
    }

    // MARK: Selecting

    @Test("Toggling select mode on starts selecting")
    func selectModeToggledEntersSelectMode() async {
        let store = BrowseFixtures.store()

        await store.send(.selectModeToggled) {
            $0.isSelecting = true
        }
    }

    @Test("Leaving select mode clears the selection")
    func selectModeToggledExitingClearsAnyExistingSelection() async {
        let store = BrowseFixtures.store(selectingState(selected: ["a", "b"]))

        await store.send(.selectModeToggled) {
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
    }

    @Test("Toggling an item adds it to the selection, and toggling it again removes it")
    func itemSelectionToggledAddsThenRemovesTheSameID() async {
        let store = BrowseFixtures.store(selectingState())

        await store.send(.itemSelectionToggled("a")) {
            $0.selectedItemIDs = ["a"]
        }
        await store.send(.itemSelectionToggled("a")) {
            $0.selectedItemIDs = []
        }
    }

    @Test("Select all selects every displayed item, and deselect all clears it")
    func selectAllTappedSelectsEveryDisplayedItem() async {
        let store = BrowseFixtures.store(selectingState())

        await store.send(.selectAllButtonTapped) {
            $0.selectedItemIDs = [folder.id, file.id]
        }
        await store.send(.deselectAllButtonTapped) {
            $0.selectedItemIDs = []
        }
    }

    // MARK: Bulk delete

    @Test("Bulk delete and bulk download with nothing selected do nothing", arguments: [
        BrowseFeature.Action.bulkDeleteButtonTapped, .bulkDownloadButtonTapped,
    ])
    func bulkActionsWithAnEmptySelectionDoNothing(action: BrowseFeature.Action) async {
        var state = selectingState()
        state.access = BrowseTestSupport.fullAccess
        let store = BrowseFixtures.store(state)

        await store.send(action)
    }

    @Test("Bulk delete shows the confirmation and checks the share impact of every selected item")
    func bulkDeleteTappedChecksShareImpactForEverySelectedItem() async {
        let checked = LockIsolated<[Set<String>]>([])
        let inFolder = [
            BrowseFixtures.folder(folder.name, in: SampleName.documents),
            BrowseFixtures.file(file.name, in: SampleName.documents),
        ]
        var state = BrowseFixtures.state(SampleName.documents, items: inFolder, access: BrowseTestSupport.fullAccess)
        state.isSelecting = true
        state.selectedItemIDs = Set(inFolder.map(\.id))
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteImpact = { _, items in
                checked.withValue { $0.append(Set(items.map(\.name))) }
                return DeleteImpact(shareCount: 3)
            }
        }

        await store.send(.bulkDeleteButtonTapped)
        await store.receive(\.delete.deleteRequested) {
            $0.delete.phase = .confirming(.selection(inFolder), .checking)
        }
        await store.receive(\.delete.deleteImpactResponse.success) {
            $0.delete.phase = .confirming(.selection(inFolder), .loaded(DeleteImpact(shareCount: 3)))
        }
        #expect(checked.value == [["A", TestFile.capitalBText]])
    }

    @Test("Confirming a bulk delete deletes every selected item in one call and leaves select mode")
    func bulkDeleteConfirmedDeletesEverySelectedItemInOneCall() async {
        var state = selectingState(selected: [folder.id, file.id])
        state.delete.phase = .confirming(.selection(state.selectedItems), .idle)
        state.favoritePaths = [folder.id]
        let deleted = LockIsolated<[Set<String>]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, items, _, onProgress in
                onProgress?(0.5)
                deleted.withValue { $0.append(Set(items.map(\.id))) }
                return DeleteOutcome()
            }
        }

        await store.send(.bulkDeleteConfirmed(permanent: false))
        await store.receive(\.delete.bulkDeleteConfirmed) {
            $0.isBulkActionInFlight = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.bulkAction)
            $0.delete.bulkDeleteProgress = 0
        }
        await store.receive(\.delete.bulkDeleteProgressed) {
            $0.delete.bulkDeleteProgress = 0.5
        }
        await store.receive(\.delete.bulkDeleteResponse.success) {
            $0.isBulkActionInFlight = false
            $0.delete.inFlight.remove(.bulkAction)
            $0.delete.bulkDeleteProgress = nil
        }
        await store.receive(\.delete.delegate.bulkDeleted) {
            $0.items = []
            $0.favoritePaths = []
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(.delegate(.tab(.favoritesChanged)))
        await store.receive(\.delegate.contentsChanged)
        #expect(deleted.value == [["A", TestFile.capitalBText]])
    }

    @Test("A pick hidden since it was selected is left out of a bulk delete and its count")
    func bulkDeleteLeavesOutAPickHiddenFilesNowHide() async {
        let dotfile = BrowseFixtures.file(TestFile.dotFile)
        var state = BrowseFixtures.state(items: [folder, file, dotfile])
        state.isSelecting = true
        state.selectedItemIDs = [folder.id, file.id, dotfile.id]
        // Turned off in another window while the three were selected.
        state.$preferences.withLock { $0.shouldShowHiddenFiles = false }
        state.delete.phase = .confirming(.selection(state.selectedItems), .idle)
        let deleted = LockIsolated<[Set<String>]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, items, _, _ in
                deleted.withValue { $0.append(Set(items.map(\.id))) }
                return DeleteOutcome()
            }
        }
        #expect(store.state.selectedItems.map(\.id) == [folder.id, file.id])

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
            $0.items = [dotfile]
            $0.isSelecting = false
            $0.selectedItemIDs = []
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(deleted.value == [[folder.id, file.id]])
    }

    @Test("A selection a setting has since hidden offers no actions and asks no delete")
    func aSelectionOnlyHiddenPicksMakeOffersNothing() async {
        let dotfile = BrowseFixtures.file(TestFile.dotFile)
        var state = BrowseFixtures.state(items: [folder, file, dotfile])
        state.isSelecting = true
        state.selectedItemIDs = [dotfile.id]
        state.$preferences.withLock { $0.shouldShowHiddenFiles = false }
        let store = BrowseFixtures.store(state)
        #expect(!store.state.hasSelectionOnScreen)
        #expect(!store.state.isDeleteActionVisible)

        await store.send(.bulkDeleteButtonTapped)
    }

    @Test("A failed bulk delete shows a readable message and keeps the selection")
    func bulkDeleteConfirmedFailureSurfacesAReadableErrorMessage() async {
        var state = selectingState(selected: [folder.id])
        state.delete.phase = .confirming(.selection(state.selectedItems), .unavailable)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, _, _, _ in throw FilesClientError.server(statusCode: 403) }
        }

        await store.send(.bulkDeleteConfirmed(permanent: false))
        await store.receive(\.delete.bulkDeleteConfirmed) {
            $0.isBulkActionInFlight = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.bulkAction)
            $0.delete.bulkDeleteProgress = 0
        }
        await store.receive(\.delete.bulkDeleteResponse.failure) {
            $0.isBulkActionInFlight = false
            $0.delete.inFlight.remove(.bulkAction)
            $0.delete.bulkDeleteProgress = nil
        }
        await store.receive(\.delete.delegate.failed) {
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 403)
                .message(titled: L10n.Error.deleteFailed)
            $0.toast.raise(.warning(FilesClientError.server(statusCode: 403).message(titled: L10n.Error.deleteFailed)))
        }
    }

    @Test("Cancel during a bulk delete ends the run and reads the folder again")
    func bulkDeleteCancelEndsTheRunAndReloads() async {
        var state = selectingState(selected: [folder.id])
        state.isBulkActionInFlight = true
        state.delete.inFlight = .bulkAction
        state.delete.bulkDeleteProgress = 0.3
        let favorites = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.serveEmptyFolders()
            $0.serveListing([])
            $0.holdFavorites(favorites)
        }

        await store.send(.bulkDeleteCancelButtonTapped) {
            $0.phase = .loading
        }
        await store.receive(\.delete.bulkDeleteStopped) {
            $0.isBulkActionInFlight = false
            $0.delete.inFlight.remove(.bulkAction)
            $0.delete.bulkDeleteProgress = nil
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.access = BrowseTestSupport.readOnlyAccess
            $0.items = []
            $0.selectedItemIDs = []
        }
        await store.receive(\.offline.availabilityRequested)
        await store.receive(.delegate(.listingAnswered(.ok)))
        favorites.open()
        await store.receive(\.favoritesResponse) {
            $0.hasLoadedFavorites = true
        }
        await store.finish()
    }

    @Test("Cancel with no bulk delete running does nothing")
    func bulkDeleteCancelWithNothingRunningDoesNothing() async {
        let store = BrowseFixtures.store(selectingState(selected: [folder.id]))

        await store.send(.bulkDeleteCancelButtonTapped)
    }

    // MARK: Downloads

    // iOS hands downloads to the app queue; macOS saves via a panel, see MacDownloadTests.
    #if os(iOS)
        @Test("Downloading hands the item to the app download queue")
        func downloadTappedHandsTheItemToTheAppDownloadQueue() async {
            let item = BrowseFixtures.file(TestFile.movie, in: TestFolder.files, size: 1_600_000_000)
            let store = BrowseFixtures.store(BrowseFixtures.state(
                TestFolder.files,
                title: TestFolder.files,
                access: BrowseTestSupport.fullAccess
            ))

            await store.send(.downloadButtonTapped(item))
            await store.receive(.delegate(.tab(.downloadRequested([item]))))
        }

        @Test("Downloading from a preview also confirms with a toast")
        func downloadTappedFromAPreviewAlsoConfirmsWithAToast() async {
            let item = BrowseFixtures.file(TestFile.movie, in: TestFolder.files)
            var state = BrowseFixtures.state(
                TestFolder.files,
                title: TestFolder.files,
                access: BrowseTestSupport.fullAccess
            )
            state.preview.previewItem = item
            let store = BrowseFixtures.store(state)

            await store.send(.downloadButtonTapped(item)) {
                $0.downloadSuccessMessage = "Downloading movie.mkv"
                $0.toast.raise(.downloaded("Downloading movie.mkv", isInPreview: true))
            }
            await store.receive(.delegate(.tab(.downloadRequested([item]))))
        }

        @Test("Bulk download queues the picked files in listing order and leaves select mode")
        func bulkDownloadTappedQueuesTheSelectionInListingOrderAndLeavesSelectMode() async {
            let photos = BrowseFixtures.folder(SampleName.photos, in: TestFolder.files)
            let notes = BrowseFixtures.file(SampleName.notesText, in: TestFolder.files, size: 1)
            let report = BrowseFixtures.file(TestFile.reportText, in: TestFolder.files, size: 1)
            var state = BrowseFixtures.state(
                TestFolder.files,
                title: TestFolder.files,
                items: [photos, notes, report],
                access: BrowseTestSupport.fullAccess
            )
            state.isSelecting = true
            state.selectedItemIDs = [report.id, notes.id]
            let store = BrowseFixtures.store(state)

            await store.send(.bulkDownloadButtonTapped) {
                $0.isSelecting = false
                $0.selectedItemIDs = []
            }
            await store.receive(.delegate(.tab(.downloadRequested([notes, report]))))
        }

        @Test("Save to Device ignores a folder")
        func downloadTappedIgnoresAFolder() async {
            let photos = BrowseFixtures.folder(SampleName.photos, in: TestFolder.files)
            let store = BrowseFixtures.store(BrowseFixtures.state(
                TestFolder.files,
                items: [photos],
                access: BrowseTestSupport.fullAccess
            ))

            await store.send(.downloadButtonTapped(photos))
        }
    #endif
}
