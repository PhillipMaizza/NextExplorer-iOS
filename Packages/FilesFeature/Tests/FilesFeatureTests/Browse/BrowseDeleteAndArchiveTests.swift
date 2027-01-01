import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseDeleteAndArchiveTests {
    let photo = BrowseFixtures.file(SampleName.vacationJPG, in: SampleName.documents)

    // MARK: Share impact of a delete

    @Test("Asking to delete shows the confirmation and checks how many shares the delete would remove")
    func deleteTappedSetsTheDeleteConfirmationItemAndChecksShareImpact() async {
        let checked = LockIsolated<[[String]]>([])
        let store = BrowseFixtures.store(BrowseFixtures.state(
            SampleName.documents,
            access: BrowseTestSupport.fullAccess
        )) {
            $0.filesClient.deleteImpact = { _, items in
                checked.withValue { $0.append(items.map(\.name)) }
                return DeleteImpact(shareCount: 2)
            }
        }

        await store.send(.deleteButtonTapped(photo))
        await store.receive(\.delete.deleteRequested) {
            $0.delete.phase = .confirming(.item(photo), .checking)
        }
        await store.receive(\.delete.deleteImpactResponse.success) {
            $0.delete.phase = .confirming(.item(photo), .loaded(DeleteImpact(shareCount: 2)))
        }
        #expect(checked.value == [[SampleName.vacationJPG]])
    }

    @Test("A failed share impact check is shown as unavailable and does not block the delete")
    func deleteTappedTreatsAFailedShareImpactCheckAsUnavailable() async {
        let store = BrowseFixtures.store(BrowseFixtures.state(
            SampleName.documents,
            access: BrowseTestSupport.fullAccess
        )) {
            $0.filesClient.deleteImpact = { _, _ in throw FilesClientError.network(TestFailure.offline) }
        }

        await store.send(.deleteButtonTapped(photo))
        await store.receive(\.delete.deleteRequested) {
            $0.delete.phase = .confirming(.item(photo), .checking)
        }
        await store.receive(\.delete.deleteImpactResponse.failure) {
            $0.delete.phase = .confirming(.item(photo), .unavailable)
        }
    }

    // MARK: Delete

    @Test("A confirmed delete removes the item and its favorite, and tells the Favorites tab")
    func deleteConfirmedRemovesTheItemAndItsFavoriteOnSuccess() async {
        var state = BrowseFixtures.state(SampleName.documents, items: [photo])
        state.favoritePaths = [photo.id]
        state.delete.phase = .confirming(.item(photo), .idle)
        let deleted = LockIsolated<[[String]]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, items, _, _ in
                deleted.withValue { $0.append(items.map(\.id)) }
                return DeleteOutcome()
            }
        }

        await store.send(.delete(.deleteConfirmed(permanent: false))) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
            $0.favoritePaths = []
        }
        await store.receive(.delegate(.favoritesChanged))
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
        #expect(deleted.value == [[photo.id]])
    }

    @Test("Deleting an item that is not a favorite does not tell the Favorites tab to refresh")
    func deleteConfirmedOfANonFavoritedItemDoesNotSignalTheFavoritesTabToRefresh() async {
        var state = BrowseFixtures.state(SampleName.documents, items: [photo])
        state.delete.phase = .confirming(.item(photo), .idle)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, _, _, _ in DeleteOutcome() }
        }

        await store.send(.delete(.deleteConfirmed(permanent: false))) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
    }

    @Test("A failed delete shows a readable message and keeps the item")
    func deleteConfirmedFailureSurfacesAReadableErrorMessageAndKeepsTheItem() async {
        var state = BrowseFixtures.state(SampleName.documents, items: [photo])
        state.delete.phase = .confirming(.item(photo), .idle)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.deleteItems = { _, _, _, _ in throw FilesClientError.server(statusCode: 403) }
        }

        await store.send(.delete(.deleteConfirmed(permanent: false))) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.delete.deleteResponse.failure) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.failed) {
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 403).userMessage
            $0.toast.raise(.warning(FilesClientError.server(statusCode: 403).userMessage))
        }
    }

    @Test("Deleting from the preview closes the cover at once and deletes after the settle delay")
    func deleteConfirmedFromPreviewDismissesTheCoverThenDeletesAfterASettle() async {
        var state = BrowseFixtures.state(SampleName.documents, items: [photo])
        state.preview.previewItem = photo
        state.delete.phase = .confirming(.item(photo), .idle)
        let clock = TestClock()
        let deletes = LockIsolated(0)
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.deleteItems = { _, _, _, _ in
                deletes.withValue { $0 += 1 }
                return DeleteOutcome()
            }
        }

        await store.send(.deleteConfirmedFromPreview(permanent: false))
        // The cover closes right away; the request waits for the settle so the row animates out of
        // the list, not in the middle of the transition.
        await store.receive(.previewDismissed)
        await store.receive(\.delete.deleteConfirmedAfterPreview) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
        #expect(deletes.value == 0)
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
        #expect(deletes.value == 1)
    }

    @Test("Deleting permanently from the preview closes the cover at once and deletes for good after the settle delay")
    func deletePermanentlyConfirmedFromPreviewDeletesForGood() async {
        var state = BrowseFixtures.state(SampleName.documents, items: [photo])
        state.preview.previewItem = photo
        state.delete.phase = .confirming(.item(photo), .idle)
        let clock = TestClock()
        let permanent = LockIsolated<[Bool]>([])
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.deleteItems = { _, _, isPermanent, _ in
                permanent.withValue { $0.append(isPermanent) }
                return DeleteOutcome()
            }
        }

        await store.send(.deleteConfirmedFromPreview(permanent: true))
        await store.receive(.previewDismissed)
        await store.receive(\.delete.deleteConfirmedAfterPreview) {
            $0.isPerformingFileAction = true
            $0.delete.phase = .idle
            $0.delete.inFlight.insert(.fileAction)
        }
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
        #expect(permanent.value.isEmpty)
        await clock.advance(by: .milliseconds(350))
        await store.receive(\.delete.deleteResponse.success) {
            $0.isPerformingFileAction = false
            $0.delete.inFlight.remove(.fileAction)
        }
        await store.receive(\.delete.delegate.deleted) {
            $0.items = []
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.removed))
        #expect(permanent.value == [true])
    }

    // MARK: Extract and compress

    @Test("Extracting a zip adds the extracted folder beside it")
    func extractZipAddsTheExtractedFolderOnSuccess() async {
        let archive = BrowseFixtures.file(FilesFeatureTestValue.bundleName)
        let extracted = BrowseFixtures.folder("bundle")
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: BrowseTestSupport.fullAccess)) {
            $0.filesClient.extractZip = { _, _, _ in extracted }
        }

        await store.send(.extractButtonTapped(archive))
        await store.receive(\.archive.extractRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Extracting…"
        }
        await store.receive(\.archive.extractResponse.success) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
        }
        await store.receive(\.archive.delegate.extracted) {
            $0.items = [archive, extracted]
            $0.selectedItemIDs = [extracted.id]
            $0.scrollTargetID = extracted.id
        }
        await store.receive(\.delegate.contentsChanged)
    }

    @Test("Extract here puts every entry of the archive in the folder on screen")
    func extractHerePlacesEveryEntryInTheFolder() async {
        let archive = BrowseFixtures.file(FilesFeatureTestValue.bundleName)
        let notes = BrowseFixtures.file(SampleName.notesText)
        let photo = BrowseFixtures.file(TestFile.aPhoto)
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: BrowseTestSupport.fullAccess)) {
            $0.filesClient.extractZipHere = { _, _, _ in [notes, photo] }
        }

        await store.send(.extractHereButtonTapped(archive))
        await store.receive(\.archive.extractRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Extracting…"
        }
        await store.receive(\.archive.extractResponse.success) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
        }
        await store.receive(\.archive.delegate.extracted) {
            $0.items = [archive, notes, photo]
            $0.selectedItemIDs = [notes.id, photo.id]
            $0.scrollTargetID = notes.id
        }
        await store.receive(\.delegate.contentsChanged)
    }

    @Test("Entries picked inside an archive come out beside it through the archive route")
    func pickedEntriesExtractBesideTheArchive() async {
        let archive = BrowseFixtures.file(FilesFeatureTestValue.bundleName)
        let extracted = BrowseFixtures.file(SampleName.notesText)
        let asked = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: BrowseTestSupport.fullAccess)) {
            $0.filesClient.extractArchiveEntries = { _, _, paths in
                asked.setValue(paths)
                return [extracted]
            }
        }

        await store.send(.extractButtonTapped(archive, entryPaths: [SampleName.notesText]))
        await store.receive(\.archive.extractRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Extracting…"
        }
        await store.receive(\.archive.extractResponse.success) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
        }
        await store.receive(\.archive.delegate.extracted) {
            $0.items = [archive, extracted]
            $0.selectedItemIDs = [extracted.id]
            $0.scrollTargetID = extracted.id
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(asked.value == [SampleName.notesText])
    }

    @Test("A failed extraction shows a readable message")
    func extractFailureSurfacesAReadableErrorMessage() async {
        let store = BrowseFixtures.store(BrowseFixtures.state(access: BrowseTestSupport.fullAccess)) {
            $0.filesClient.extractZip = { _, _, _ in throw FilesClientError.server(statusCode: 415) }
        }

        await store.send(.extractButtonTapped(BrowseFixtures.file(FilesFeatureTestValue.bundleName)))
        await store.receive(\.archive.extractRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Extracting…"
        }
        await store.receive(\.archive.extractResponse.failure) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
        }
        await store.receive(\.archive.delegate.failed) {
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 415).userMessage
            $0.toast.raise(.warning(FilesClientError.server(statusCode: 415).userMessage))
        }
    }
}

enum BrowseDeleteAndArchiveConstants {
    static let rightPassword = "open sesame"
    static let wrongPassword = "guess"
}
