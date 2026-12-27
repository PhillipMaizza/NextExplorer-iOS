import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension BrowseDeleteAndArchiveTests {
    func installZipPasswords(_ deps: inout DependencyValues, sent: LockIsolated<[String?]>, extracted: FileItem) {
        deps.filesClient.extractZip = { _, _, password in
            sent.withValue { $0.append(password) }
            switch password {
            case nil: throw FilesClientError.archivePasswordRequired
            case BrowseDeleteAndArchiveConstants.rightPassword: return extracted
            default: throw FilesClientError.archiveInvalidPassword
            }
        }
    }

    func submitArchivePassword(_ store: TestStoreOf<BrowseFeature>, _ password: String) async {
        await store.send(.archivePasswordSubmitted(password))
        await store.receive(\.archive.archivePasswordSubmitted) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Extracting…"
        }
    }

    func receivePasswordAsked(
        _ store: TestStoreOf<BrowseFeature>,
        _ prompt: @escaping (inout BrowseFeature.State) -> Void
    ) async {
        await store.receive(\.archive.archivePasswordRequired) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
            prompt(&$0)
        }
    }

    @Test("A protected zip asks for its password, says when it is wrong, and extracts with the right one")
    func protectedZipAsksForItsPasswordUntilItIsRight() async {
        let archive = BrowseFixtures.file(TestFile.bundleZip)
        let extracted = BrowseFixtures.folder("bundle")
        let sent = LockIsolated<[String?]>([])
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: BrowseTestSupport.fullAccess)) {
            installZipPasswords(&$0, sent: sent, extracted: extracted)
        }
        let prompt = BrowseFeature.ArchivePasswordPrompt(item: archive, destination: .newFolder)

        await store.send(.extractButtonTapped(archive))
        await store.receive(\.archive.extractRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Extracting…"
        }
        await receivePasswordAsked(store) { $0.archive.archivePasswordPrompt = prompt }
        await store.send(.archivePasswordSubmitted(""))
        await store.receive(\.archive.archivePasswordSubmitted)
        await submitArchivePassword(store, BrowseDeleteAndArchiveConstants.wrongPassword)
        await receivePasswordAsked(store) { $0.archive.archivePasswordPrompt?.invalidAttempts = 1 }
        await submitArchivePassword(store, BrowseDeleteAndArchiveConstants.rightPassword)
        await store.receive(\.archive.extractResponse.success) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
            $0.archive.archivePasswordPrompt = nil
        }
        await store.receive(\.archive.delegate.extracted) {
            $0.items = [archive, extracted]
            $0.selectedItemIDs = [extracted.id]
            $0.scrollTargetID = extracted.id
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(sent.value == [
            nil,
            BrowseDeleteAndArchiveConstants.wrongPassword,
            BrowseDeleteAndArchiveConstants.rightPassword,
        ])
    }

    @Test("Cancelling the password prompt leaves the archive alone")
    func cancellingThePasswordPromptClosesIt() async {
        let archive = BrowseFixtures.file(TestFile.bundleZip)
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: BrowseTestSupport.fullAccess)) {
            $0.filesClient.extractZipHere = { _, _, _ in throw FilesClientError.archivePasswordRequired }
        }

        await store.send(.extractHereButtonTapped(archive))
        await store.receive(\.archive.extractRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Extracting…"
        }
        await store.receive(\.archive.archivePasswordRequired) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
            $0.archive.archivePasswordPrompt = BrowseFeature.ArchivePasswordPrompt(
                item: archive,
                destination: .currentFolder
            )
        }
        await store.send(.archivePasswordCancelled)
        await store.receive(\.archive.archivePasswordCancelled) {
            $0.archive.archivePasswordPrompt = nil
        }
    }

    @Test("Compressing adds the new archive, then reloads the listing so it carries the server's metadata")
    func compressTappedAddsTheNewArchiveOnSuccess() async {
        let folder = BrowseFixtures.folder(SampleName.photos, in: SampleName.documents)
        let archive = BrowseFixtures.file(TestFile.capitalPhotosArchive, in: SampleName.documents)
        let favorites = AsyncGate()
        let state = BrowseFixtures.state(SampleName.documents, items: [folder], access: BrowseTestSupport.fullAccess)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.compressItems = { _, _ in archive }
            $0.serveEmptyFolders()
            $0.serveListing([folder, archive], access: BrowseTestSupport.fullAccess)
            $0.holdFavorites(favorites)
        }

        await store.send(.compressButtonTapped(folder))
        await store.receive(\.archive.compressRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Compressing…"
        }
        await store.receive(\.archive.compressResponse.success) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
        }
        await store.receive(\.archive.delegate.compressed) {
            $0.items = [folder, archive]
            $0.selectedItemIDs = [archive.id]
            $0.scrollTargetID = archive.id
            $0.phase = .loading
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
        }
        await store.receive(\.offline.availabilityRequested)
        await store.receive(.delegate(.listingAnswered(.ok)))
        await store.receive(\.offline.offlineAvailabilityComputed)
        favorites.open()
        await store.receive(\.favoritesResponse) {
            $0.hasLoadedFavorites = true
        }
        await store.finish()
    }

    @Test("Compressing a selection sends every selected item in one request, as the web does")
    func compressSelectionSendsEverySelectedItem() async {
        let picked = [
            BrowseFixtures.folder(SampleName.photos, in: SampleName.documents),
            BrowseFixtures.file(SampleName.notesText, in: SampleName.documents),
        ]
        let sent = LockIsolated<[String]>([])
        var state = BrowseFixtures.state(SampleName.documents, items: picked, access: BrowseTestSupport.fullAccess)
        state.selectedItemIDs = Set(picked.map(\.id))
        let store = BrowseFixtures.store(state) {
            $0.filesClient.compressItems = { _, items in
                sent.setValue(items.map(\.id))
                throw FilesClientError.server(statusCode: 403)
            }
        }

        await store.send(.compressSelectionButtonTapped)
        await store.receive(\.archive.compressRequested) {
            $0.isPerformingFileAction = true
            $0.archive.inFlight = .fileAction
            $0.archive.fileActionProgressMessage = "Compressing…"
        }
        await store.receive(\.archive.compressResponse.failure) {
            $0.isPerformingFileAction = false
            $0.archive.inFlight = []
            $0.archive.fileActionProgressMessage = nil
        }
        await store.receive(\.archive.delegate.failed) {
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 403)
                .message(titled: L10n.Error.archiveFailed)
            $0.toast.raise(.warning(FilesClientError.server(statusCode: 403).message(titled: L10n.Error.archiveFailed)))
        }
        #expect(Set(sent.value) == Set(picked.map(\.id)))
    }

    @Test("Compress and Extract do nothing where the server refuses new files or folders")
    func archiveActionsFollowTheCreateFlags() async {
        let archive = BrowseFixtures.file(TestFile.bundleZip)
        let filesOnly = FileAccess(
            canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: true, canDownload: true,
            canCreateFolder: false, canCreateFile: true
        )
        let readOnly = FileAccess(
            canRead: true, canWrite: true, canUpload: false, canDelete: true, canShare: true, canDownload: true,
            canCreateFolder: false, canCreateFile: false
        )
        #expect(filesOnly.canCompress && !filesOnly.canExtract)
        #expect(!readOnly.canCompress)

        await BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: filesOnly))
            .send(.extractButtonTapped(archive))
        await BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: readOnly))
            .send(.compressButtonTapped(archive))
    }
}
