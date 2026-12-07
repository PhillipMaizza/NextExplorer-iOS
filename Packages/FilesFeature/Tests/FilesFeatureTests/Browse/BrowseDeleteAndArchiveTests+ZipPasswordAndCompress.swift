import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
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
        await store.send(.archivePasswordSubmitted(password)) {
            $0.isPerformingFileAction = true
            $0.fileActionProgressMessage = "Extracting…"
        }
    }

    @Test("A protected zip asks for its password, says when it is wrong, and extracts with the right one")
    func protectedZipAsksForItsPasswordUntilItIsRight() async {
        let archive = BrowseFixtures.file(FilesFeatureTestValue.bundleName)
        let extracted = BrowseFixtures.folder("bundle")
        let sent = LockIsolated<[String?]>([])
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: BrowseTestSupport.fullAccess)) {
            installZipPasswords(&$0, sent: sent, extracted: extracted)
        }
        let prompt = BrowseFeature.ArchivePasswordPrompt(item: archive, destination: .newFolder)

        await store.send(.extractTapped(archive)) {
            $0.isPerformingFileAction = true
            $0.fileActionProgressMessage = "Extracting…"
        }
        await store.receive(\.archivePasswordRequired) {
            $0.isPerformingFileAction = false
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = prompt
        }
        await store.send(.archivePasswordSubmitted(""))
        await submitArchivePassword(store, BrowseDeleteAndArchiveConstants.wrongPassword)
        await store.receive(\.archivePasswordRequired) {
            $0.isPerformingFileAction = false
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt?.invalidAttempts = 1
        }
        await submitArchivePassword(store, BrowseDeleteAndArchiveConstants.rightPassword)
        await store.receive(\.extractResponse.success) {
            $0.isPerformingFileAction = false
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = nil
            $0.items = [archive, extracted]
            $0.selectedItemIDs = [extracted.id]
            $0.scrollTargetID = extracted.id
        }
        #expect(sent.value == [
            nil,
            BrowseDeleteAndArchiveConstants.wrongPassword,
            BrowseDeleteAndArchiveConstants.rightPassword,
        ])
    }

    @Test("Cancelling the password prompt leaves the archive alone")
    func cancellingThePasswordPromptClosesIt() async {
        let archive = BrowseFixtures.file(FilesFeatureTestValue.bundleName)
        let store = BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: BrowseTestSupport.fullAccess)) {
            $0.filesClient.extractZipHere = { _, _, _ in throw FilesClientError.archivePasswordRequired }
        }

        await store.send(.extractHereTapped(archive)) {
            $0.isPerformingFileAction = true
            $0.fileActionProgressMessage = "Extracting…"
        }
        await store.receive(\.archivePasswordRequired) {
            $0.isPerformingFileAction = false
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = BrowseFeature.ArchivePasswordPrompt(item: archive, destination: .currentFolder)
        }
        await store.send(.archivePasswordCancelled) {
            $0.archivePasswordPrompt = nil
        }
    }

    @Test("Compressing adds the new archive, then reloads the listing so it carries the server's metadata")
    func compressTappedAddsTheNewArchiveOnSuccess() async {
        let folder = BrowseFixtures.folder(SampleName.photos, in: SampleName.documents)
        let archive = BrowseFixtures.file("Photos.zip", in: SampleName.documents)
        let favorites = AsyncGate()
        let state = BrowseFixtures.state(SampleName.documents, items: [folder], access: BrowseTestSupport.fullAccess)
        let store = BrowseFixtures.store(state) {
            $0.filesClient.compressItems = { _, _ in archive }
            $0.serveEmptyFolders()
            $0.serveListing([folder, archive], access: BrowseTestSupport.fullAccess)
            $0.holdFavorites(favorites)
        }

        await store.send(.compressTapped(folder)) {
            $0.isPerformingFileAction = true
            $0.fileActionProgressMessage = "Compressing…"
        }
        await store.receive(\.compressResponse.success) {
            $0.isPerformingFileAction = false
            $0.fileActionProgressMessage = nil
            $0.items = [folder, archive]
            $0.selectedItemIDs = [archive.id]
            $0.scrollTargetID = archive.id
            $0.phase = .loading
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
        }
        await store.receive(\.offlineAvailabilityComputed)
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

        await store.send(.compressSelectionTapped) {
            $0.isPerformingFileAction = true
            $0.fileActionProgressMessage = "Compressing…"
        }
        await store.receive(\.compressResponse.failure) {
            $0.isPerformingFileAction = false
            $0.fileActionProgressMessage = nil
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 403).userMessage
        }
        #expect(Set(sent.value) == Set(picked.map(\.id)))
    }

    @Test("Compress and Extract do nothing where the server refuses new files or folders")
    func archiveActionsFollowTheCreateFlags() async {
        let archive = BrowseFixtures.file(FilesFeatureTestValue.bundleName)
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
            .send(.extractTapped(archive))
        await BrowseFixtures.store(BrowseFixtures.state(items: [archive], access: readOnly))
            .send(.compressTapped(archive))
    }

    @Test("A failed compression shows a readable message")
    func compressTappedFailureSurfacesAReadableErrorMessage() async {
        let store = BrowseFixtures.store(BrowseFixtures.state(
            SampleName.documents,
            access: BrowseTestSupport.fullAccess
        )) {
            $0.filesClient.compressItems = { _, _ in throw FilesClientError.server(statusCode: 403) }
        }

        await store.send(.compressTapped(BrowseFixtures.folder(SampleName.photos, in: SampleName.documents))) {
            $0.isPerformingFileAction = true
            $0.fileActionProgressMessage = "Compressing…"
        }
        await store.receive(\.compressResponse.failure) {
            $0.isPerformingFileAction = false
            $0.fileActionProgressMessage = nil
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 403).userMessage
        }
    }
}
