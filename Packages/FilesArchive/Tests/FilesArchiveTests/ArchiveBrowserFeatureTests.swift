import ComposableArchitecture
import CoreModels
@testable import FilesArchive
import FilesArchiveReader
import FilesClient
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ArchiveBrowserFeatureTests {
    private let archive = FileItem(
        name: TestFile.bundleZip,
        path: TestFolder.files,
        dateModified: MockDate.date,
        size: 0,
        kind: TestKind.archive
    )
    private let photos = ArchiveListingEntry(
        path: SampleName.photos,
        name: SampleName.photos,
        isDirectory: true,
        size: nil
    )
    let notes = ArchiveListingEntry(
        path: SampleName.notesText,
        name: SampleName.notesText,
        isDirectory: false,
        size: 71
    )
    private let photo = ArchiveListingEntry(path: TestFile.photo, name: TestFile.photo, isDirectory: false, size: 10264)
    private let locked = ArchiveListingEntry(
        path: SampleName.reportPDF,
        name: SampleName.reportPDF,
        isDirectory: false,
        size: 640,
        isEncrypted: true
    )
    private var inPhotos: ArchiveListingEntry {
        ArchiveListingEntry(
            path: "\(SampleName.photos)/\(TestFile.aPhoto)",
            name: TestFile.aPhoto,
            isDirectory: false,
            size: 2048
        )
    }

    private var root: [ArchiveListingEntry] {
        [photos, notes, photo, locked]
    }

    func store(
        localFileURL: URL? = nil,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<ArchiveBrowserFeature> {
        TestStore(
            initialState: ArchiveBrowserFeature.State(
                archive: archive,
                serverURL: TestHost.serverURL,
                localFileURL: localFileURL
            )
        ) {
            ArchiveBrowserFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(archiveExtensions: [
                TestKind.archive,
                TestKind.sevenZip,
            ]) }
            $0.filesClient.listArchive = { [root, inPhotos] _, _, inside in
                ArchiveListing(inside: inside, entries: inside.isEmpty ? root : [inPhotos])
            }
            configure(&$0)
        }
    }

    func openRoot(_ store: TestStoreOf<ArchiveBrowserFeature>) async {
        await store.send(.task) { $0.phase = .loading }
        await store.receive(\.sourceResolved.success) { $0.source = .server }
        await store.receive(\.levelResponse) {
            $0.levels[""] = root
            $0.phase = .loaded
        }
    }

    @Test("A server that browses this kind of archive lists its top level through the archive route")
    func serverListsTopLevel() async {
        await openRoot(store())
    }

    @Test("A server too old to browse archives downloads the archive and reads it on the Mac")
    func olderServerReadsLocally() async {
        let downloaded = URL(fileURLWithPath: "/tmp/\(TestFile.bundleZip)")
        let store = store {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.downloadRawFile = { _, _ in downloaded }
            $0.archiveReader.list = { [root] _, _, inside in ArchiveListing(inside: inside, entries: root) }
        }

        await store.send(.task) { $0.phase = .loading }
        await store.receive(\.sourceResolved.success) { $0.source = .local(downloaded) }
        await store.receive(\.levelResponse) {
            $0.levels[""] = root
            $0.phase = .loaded
        }
    }

    @Test("The arrow keys walk the grid without leaving it and Return opens the marked item")
    func theKeyboardWalksTheGrid() async {
        var state = ArchiveBrowserFeature.State(archive: archive, serverURL: TestHost.serverURL)
        state.levels = ["": root]
        state.phase = .loaded
        let store = TestStore(initialState: state) { ArchiveBrowserFeature() }

        await store.send(.highlightOpened)
        await store.send(.highlightMoved(by: 1)) { $0.highlightedPath = photos.path }
        await store.send(.highlightMoved(by: 10)) { $0.highlightedPath = locked.path }
        await store.send(.highlightOpened)
        await store.receive(\.fileOpened) {
            $0.entry = .init(path: locked.path, phase: .failed(L10n.Archive.entryEncrypted))
        }
    }

    @Test("A password protected file read on the device is marked like one the server lists", arguments: [true, false])
    func localEntriesKeepTheirLock(isEncrypted: Bool) {
        let entry = ArchiveEntry(
            path: SampleName.reportPDF,
            isDirectory: false,
            size: 640,
            dateModified: nil,
            isEncrypted: isEncrypted
        )
        #expect(ArchiveReaderClient.level(of: [entry], inside: "").entries.map(\.isEncrypted) == [isEncrypted])
    }

    @Test("A folder lists once, and a crumb back to the top shows the level already listed")
    func crumbReusesListedLevel() async {
        let store = store()
        await openRoot(store)

        await store.send(.folderOpened(SampleName.photos)) {
            $0.path = [SampleName.photos]
            $0.phase = .loading
        }
        await store.receive(\.levelResponse) {
            $0.levels[SampleName.photos] = [inPhotos]
            $0.phase = .loaded
        }
        await store.send(.crumbButtonTapped(0)) { $0.path = [] }
        await store.send(.folderOpened(SampleName.photos)) { $0.path = [SampleName.photos] }
    }

    @Test("Going back before a folder answers drops the late answer for that folder")
    func backCancelsStaleListing() async {
        let store = store {
            $0.filesClient.listArchive = { [root] _, _, inside in
                if !inside.isEmpty {
                    try await suspendUntilCancelled()
                }
                return ArchiveListing(inside: inside, entries: root)
            }
        }
        await openRoot(store)

        await store.send(.folderOpened(SampleName.photos)) {
            $0.path = [SampleName.photos]
            $0.phase = .loading
        }
        await store.send(.backButtonTapped) {
            $0.path = []
            $0.phase = .loaded
        }
    }

    @Test("An encrypted file says so without asking the server for it")
    func encryptedFileRefusesToOpen() async {
        let store = store()
        await openRoot(store)

        await store.send(.fileOpened(locked)) {
            $0.entry = .init(path: SampleName.reportPDF, phase: .failed(L10n.Archive.entryEncrypted))
        }
        #expect(!store.state.canExtract)
    }

    @Test("Archives whose ids differ only by a slash or an underscore never share a scratch folder")
    func scratchFoldersDoNotCollide() {
        let nested = archive.changing(name: "b.zip", path: "a")
        let flat = archive.changing(name: "a_b.zip", path: "")

        #expect(ArchiveBrowserFeature.scratchDirectory(for: nested) != ArchiveBrowserFeature
            .scratchDirectory(for: flat))
    }

    @Test("Two accounts opening the same archive path never share a scratch folder")
    func scratchFoldersAreKeptPerAccount() {
        let alice = CacheAccountScope.withPinned(TestAccountID.alice) {
            ArchiveBrowserFeature.scratchDirectory(for: archive)
        }
        let bob = CacheAccountScope.withPinned(TestAccountID.bob) {
            ArchiveBrowserFeature.scratchDirectory(for: archive)
        }

        #expect(alice != bob)
    }

    @Test("A thumbnail never lands on the file an archive entry named Thumbnails/x opens to")
    func thumbnailsStayOutOfOpenedEntries() {
        let opened = ArchiveBrowserFeature.scratchDirectory(for: archive).appendingPathComponent("Thumbnails/a.png")
        let thumbnail = ArchiveBrowserFeature.thumbnailDirectory(for: archive)
            .appendingPathComponent(TestFile.screenshot)

        #expect(opened != thumbnail)
    }

    @Test("A file opens from only its own bytes, steps to the next file, and Back returns to the folder")
    func fileOpensStepsAndCloses() async {
        let scratch = ArchiveBrowserFeature.scratchDirectory(for: archive)
        let moves = LockIsolated<[[URL]]>([])
        let store = store {
            $0.filesClient.downloadArchiveEntry = { _, _, entryPath in URL(fileURLWithPath: "/\(entryPath)") }
            $0.sessionScratchStore
                .move = { source, destination in moves.withValue { $0.append([source, destination]) } }
        }
        await openRoot(store)

        await store.send(.fileOpened(notes)) { $0.entry = .init(path: SampleName.notesText, phase: .loading) }
        await store.receive(\.entryResponse) {
            $0.entry?.phase = .loaded(scratch.appendingPathComponent(SampleName.notesText))
        }
        #expect(moves.value == [[
            URL(fileURLWithPath: "/\(SampleName.notesText)"),
            scratch.appendingPathComponent(SampleName.notesText),
        ]])

        await store.send(.stepped(1))
        await store.receive(\.fileOpened) { $0.entry = .init(path: TestFile.photo, phase: .loading) }
        await store.receive(\.entryResponse) {
            $0.entry?.phase = .loaded(scratch.appendingPathComponent(TestFile.photo))
        }
        await store.send(.backButtonTapped) { $0.entry = nil }
        await store.send(.backButtonTapped)
    }

    @Test("An asset beside the open file is written to scratch and handed back by its relative path")
    func assetResolvesNextToTheOpenFile() async {
        let scratch = ArchiveBrowserFeature.scratchDirectory(for: archive)
        let prepared = LockIsolated<[URL]>([])
        let store = store {
            $0.filesClient.downloadArchiveEntry = { _, _, entryPath in URL(fileURLWithPath: "/\(entryPath)") }
            $0.sessionScratchStore.prepare = { url in prepared.withValue { $0.append(url) } }
        }
        await openRoot(store)
        await store.send(.fileOpened(inPhotos)) { $0.entry = .init(path: inPhotos.path, phase: .loading) }
        await store.receive(\.entryResponse) {
            $0.entry?.phase = .loaded(scratch.appendingPathComponent(inPhotos.path))
        }

        await store.send(.assetRequested(TestFile.logo))
        let asset = scratch.appendingPathComponent("assets/\(SampleName.photos)/logo.png")
        await store.receive(\.assetResolved) { $0.entry?.assets[TestFile.logo] = asset }
        #expect(prepared.value == [asset])
    }

    @Test("Retry after a listing fails lists the archive again")
    func retryListsAgain() async {
        let hasFailed = LockIsolated(false)
        let store = store {
            $0.filesClient.listArchive = { [root] _, _, inside in
                guard hasFailed.value else {
                    hasFailed.setValue(true)
                    throw FilesClientError.server(statusCode: HTTPStatus.conflict.rawValue)
                }
                return ArchiveListing(inside: inside, entries: root)
            }
        }

        await store.send(.task) { $0.phase = .loading }
        await store.receive(\.sourceResolved.success) { $0.source = .server }
        await store.receive(\.levelResponse) { $0.phase = .failed(L10n.Archive.passwordProtected) }
        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.levelResponse) {
            $0.levels[""] = root
            $0.phase = .loaded
        }
    }

    @Test("Extract takes the whole archive at the top, the folder inside it, or the open file")
    func extractPathsFollowWhereYouAre() {
        var state = ArchiveBrowserFeature.State(archive: archive, serverURL: TestHost.serverURL)
        #expect(state.extractPaths == nil)
        state.path = [SampleName.photos]
        #expect(state.extractPaths == [SampleName.photos])
        state.entry = .init(path: inPhotos.path, phase: .loading)
        #expect(state.extractPaths == [inPhotos.path])
    }

    @Test("Crumbs name the archive, each folder, and the open file")
    func crumbsNameEveryLevel() {
        var state = ArchiveBrowserFeature.State(archive: archive, serverURL: TestHost.serverURL)
        state.path = [SampleName.photos]
        state.entry = .init(path: inPhotos.path, phase: .loading)
        #expect(state.crumbs == [TestFile.bundleZip, SampleName.photos, TestFile.aPhoto])
    }

    @Test("The page of an archive that won't open names the problem once, then the reason", arguments: [
        (DataPhase.failed(L10n.Archive.openArchiveFailed), L10n.Archive.openArchiveFailed),
        (.failed(L10n.Archive.unreadable), L10n.Archive.openArchiveFailed + " " + L10n.Archive.unreadable),
        (.loaded, nil),
    ] as [(DataPhase, String?)])
    func openingFailureNamesTheProblemOnce(phase: DataPhase, expected: String?) {
        var state = ArchiveBrowserFeature.State(archive: archive, serverURL: TestHost.serverURL)
        state.phase = phase
        #expect(state.openingFailure == expected)
    }

    @Test("A column sorts by its values, a second tap turns the order around")
    func sortingAColumn() async {
        let store = store()
        await openRoot(store)
        let bySize = [photos, notes, locked, photo].map(\.path)

        await store.send(.sortColumnTapped(.size)) { $0.sortOption = .size }
        #expect(store.state.tableItems.map(\.id) == bySize)
        await store.send(.sortColumnTapped(.size)) { $0.sortDirection = .descending }
        #expect(store.state.tableItems.map(\.id) == [photos, photo, locked, notes].map(\.path))
    }
}
