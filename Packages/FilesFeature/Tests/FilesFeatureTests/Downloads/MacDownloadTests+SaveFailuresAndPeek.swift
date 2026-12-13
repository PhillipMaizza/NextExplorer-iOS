import CoreModels
import FilesSupport
import FilesSupportTestSupport
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Localization
    import NetworkClient
    import Testing
    import TestUtils

    extension MacDownloadTests {
        @Test("An unreadable subfolder fails the save instead of leaving files out")
        func anUnreadableSubfolderFailsTheSaveInsteadOfLeavingFilesOut() async throws {
            let folder = FileItem(
                name: TestFolder.trip,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            let nested = FileItem(
                name: "Locked",
                path: TestFolder.trip,
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            let target = try temporaryFolder().appendingPathComponent(TestFolder.trip)
            let access = access
            let client = FilesClient().with {
                $0.browse = { _, path in
                    guard path == TestFolder.trip else { throw FilesClientError.forbidden(message: nil) }
                    return BrowseResult(items: [nested], access: access, path: path)
                }
            }

            await #expect(throws: (any Error).self) {
                try await MacDownloadSaving.save(
                    DownloadSaveRequest(item: folder, target: .replacing(target)), serverURL: self.serverURL,
                    filesClient: client
                ) { _ in }
            }
            #expect(!FileManager.default.fileExists(atPath: target.path))
        }

        func installProgressDownload(_ deps: inout DependencyValues) {
            deps.uuid = .incrementing
            deps.date = .constant(MockDate.date)
            deps.filesClient.flushDownloadConnections = {}
            deps.filesClient.downloadItem = { _, _, onProgress in
                onProgress(TransferProgress(receivedBytes: 5, expectedBytes: 5))
                return try Self.downloadedFile(TestValue.hello)
            }
        }

        @Test("The queue saves in Finder, reports byte progress and remembers where the file landed")
        func theQueueSavesInFinderAndRemembersWhere() async throws {
            let item = BrowseFixtures.file(TestFile.reportText, in: TestFolder.docs, kind: TestKind.text, size: 5)
            let target = try temporaryFolder().appendingPathComponent(TestFile.reportText)
            let jobID = UUID(0)
            let store = TestStore(initialState: DownloadQueueFeature.State(serverURL: serverURL)) {
                DownloadQueueFeature()
            } withDependencies: {
                installProgressDownload(&$0)
            }

            await store.send(.enqueueSaves([DownloadSaveRequest(item: item, target: .replacing(target))])) {
                $0.jobs = [DownloadQueueFeature.DownloadJob(
                    id: jobID,
                    item: item,
                    status: .queued,
                    saveTarget: .replacing(target)
                )]
            }
            await store.receive(\.startNextIfIdle) {
                $0.jobs[id: jobID]?.status = .running
                $0.jobs[id: jobID]?.startedAt = MockDate.date
            }
            await store.receive(\.progress) {
                $0.jobs[id: jobID]?.receivedBytes = 5
                $0.jobs[id: jobID]?.expectedBytes = 5
            }
            await store.receive(\.downloadResponse) {
                $0.jobs[id: jobID]?.status = .completed
                $0.jobs[id: jobID]?.savedURL = target
            }
            await store.receive(.delegate(.itemSaved))
            await store.receive(.delegate(.queueFinished(DownloadQueueFeature.FinishSummary(
                savedCount: 1,
                failedCount: 0,
                lastSavedURL: target
            ))))

            #expect(try String(contentsOf: target, encoding: .utf8) == TestValue.hello)
        }

        @Test("A disk failure during a save reads as a local problem, not a network one")
        func aDiskFailureDuringASaveReadsAsALocalProblem() async throws {
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 4,
                kind: TestKind.text
            )
            let blocker = try temporaryFolder().appendingPathComponent("blocker")
            try Data("not a folder".utf8).write(to: blocker)
            let client = FilesClient().with { $0.downloadItem = { _, _, _ in try Self.downloadedFile("data") } }

            await #expect {
                try await MacDownloadSaving.save(
                    DownloadSaveRequest(item: item, target: .replacing(blocker.appendingPathComponent(TestFile.aText))),
                    serverURL: self.serverURL, filesClient: client
                ) { _ in }
            } throws: { error in
                guard case .decoding = error as? FilesClientError else { return false }
                return true
            }
        }

        @Test("A saved folder keeps its own name in the queue, a zip download gets the zip name")
        func aSavedFolderKeepsItsOwnNameInTheQueue() {
            let folder = FileItem(
                name: TestFolder.trip,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            let save = DownloadQueueFeature.DownloadJob(
                id: UUID(0),
                item: folder,
                status: .queued,
                saveTarget: .into(URL(fileURLWithPath: TestPath.tmp))
            )
            let zip = DownloadQueueFeature.DownloadJob(id: UUID(1), item: folder, status: .queued)

            #expect(save.fileName == TestFolder.trip)
            #expect(zip.fileName == "Trip.zip")
        }

        @Test("Peek summarizes archives, binaries, large downloads and large libvlc media unless saved offline")
        func peekSummarizesArchivesBinariesAndLargeDownloads() {
            let tooLarge = MacPeekContent.Kind.byteLimit + 1
            let archive = BrowseFixtures.file(TestFile.archive, kind: TestKind.archive, size: 10)
            let binary = BrowseFixtures.file("backup.7z", kind: TestKind.sevenZip, size: 10)
            let movie = BrowseFixtures.file(SampleName.clipMP4, kind: TestKind.video, size: tooLarge)
            let film = BrowseFixtures.file("film.mkv", kind: TestKind.mkv, size: tooLarge)
            let report = BrowseFixtures.file(SampleName.reportPDF, kind: TestKind.pdf, size: tooLarge)
            let folder = FileItem(
                name: TestFolder.docs, path: "", dateModified: MockDate.date, size: tooLarge,
                kind: FileItem.directoryKind
            )
            let photo = BrowseFixtures.file(TestFile.aPhoto, kind: TestKind.photo, size: 1_000)

            #expect(MacPeekContent.Kind(archive, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(binary, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(report, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(report, isSavedOffline: true) == .document)
            #expect(MacPeekContent.Kind(movie, isSavedOffline: false) == .media)
            #expect(MacPeekContent.Kind(film, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(film, isSavedOffline: true) == .media)
            #expect(MacPeekContent.Kind(folder, isSavedOffline: false) == .folder)
            #expect(MacPeekContent.Kind(photo, isSavedOffline: false) == .image)
        }

        @Test("A folder peek lists folders first, hides dot files and counts what it leaves out")
        func aFolderPeekListsFoldersFirstAndCountsWhatItLeavesOut() {
            let files = (1 ... MacPeekFolder.shownCount + 1).map {
                FileItem(name: "file \($0).txt", path: "", dateModified: MockDate.date, size: 1, kind: TestKind.text)
            }
            let folder = FileItem(
                name: TestFolder.docs,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            let hidden = FileItem(name: TestFile.dotFile, path: "", dateModified: MockDate.date, size: 1, kind: "env")
            let shown = MacPeekFolder.visible(files.reversed() + [hidden, folder], showsHiddenFiles: false)

            #expect(shown.first == folder)
            #expect(shown.dropFirst().first?.name == "file 1.txt")
            #expect(!shown.contains(hidden))
            #expect(MacPeekFolder.summary(shown) == L10n.Browse.contentSummary(
                FolderContentSummary.text(for: shown) ?? "",
                L10n.FileInfo.moreSelected(shown.count - MacPeekFolder.shownCount)
            ))
        }
    }
#endif
