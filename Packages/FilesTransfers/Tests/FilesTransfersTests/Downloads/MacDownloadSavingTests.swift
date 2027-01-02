import CoreModels
import FilesSupportTestSupport
import TestUtils
#if os(macOS)
    import ComposableArchitecture
    import FilesClient
    @testable import FilesTransfers
    import Foundation
    import NetworkClient
    import Testing

    @MainActor
    @Suite(.isolatedDependencies)
    struct MacDownloadSavingTests {
        let serverURL = SettingsTestSupport.serverURL
        let access = BrowseTestSupport.fullAccess

        private enum Constants {
            static let savesAtOnce = 24
        }

        nonisolated static func downloadedFile(_ contents: String) throws -> URL {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
            try Data(contents.utf8).write(to: url)
            return url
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

        @Test("A file lands at the chosen place, replacing what was there")
        func aFileLandsAtTheChosenPlaceReplacingWhatWasThere() async throws {
            let item = FileItem(
                name: TestFile.reportText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 5,
                kind: TestKind.text
            )
            let target = try temporaryFolder().appendingPathComponent("Saved report.txt")
            try Data(TestValue.outdated.utf8).write(to: target)
            let client = FilesClient()
                .with { $0.downloadItem = { _, _, _ in try Self.downloadedFile(TestValue.hello) } }

            let saved = try await MacDownloadSaving.save(
                DownloadSaveRequest(item: item, target: .replacing(target)), serverURL: serverURL, filesClient: client
            ) { _ in }

            #expect(saved == target)
            #expect(try String(contentsOf: target, encoding: .utf8) == TestValue.hello)
        }

        @Test("Saving into a folder never overwrites and never escapes it")
        func intoAFolderNeverOverwritesAndNeverEscapesIt() async throws {
            let folder = try temporaryFolder()
            try Data(TestValue.mine.utf8).write(to: folder.appendingPathComponent(TestFile.aText))
            let clashing = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let hostile = FileItem(
                name: "../../escape.txt",
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let client = FilesClient().with { $0.downloadItem = { _, _, _ in try Self.downloadedFile("new") } }

            let renamed = try await MacDownloadSaving.save(
                DownloadSaveRequest(item: clashing, target: .into(folder)), serverURL: serverURL, filesClient: client
            ) { _ in }
            let contained = try await MacDownloadSaving.save(
                DownloadSaveRequest(item: hostile, target: .into(folder)), serverURL: serverURL, filesClient: client
            ) { _ in }

            #expect(renamed.lastPathComponent == TestFile.spacedText)
            #expect(try String(contentsOf: folder.appendingPathComponent(TestFile.aText), encoding: .utf8) == TestValue
                .mine)
            #expect(contained.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL)
            #expect(contained.lastPathComponent == TestFile.escapeText)
        }

        @Test("A file that takes the name while the download runs is kept", arguments: [false, true])
        func aFileThatTakesTheNameMeanwhileIsKept(isDirectory: Bool) async throws {
            let folder = try temporaryFolder()
            let photo = BrowseFixtures.file(TestFile.aPhoto, in: TestFolder.trip, kind: TestKind.photo, size: 5)
            let item = isDirectory ? BrowseFixtures.folder(TestFolder.trip) : photo
            let taken = folder.appendingPathComponent(item.name)
            let access = access
            let client = FilesClient().with {
                $0.browse = { _, path in BrowseResult(items: [photo], access: access, path: path) }
                $0.downloadItem = { _, _, _ in
                    try Data(TestValue.mine.utf8).write(to: taken)
                    return try Self.downloadedFile(TestValue.hello)
                }
            }

            let saved = try await MacDownloadSaving.save(
                DownloadSaveRequest(item: item, target: .into(folder)), serverURL: serverURL, filesClient: client
            ) { _ in }

            #expect(try Data(contentsOf: taken) == Data(TestValue.mine.utf8))
            #expect(saved != taken)
            let file = isDirectory ? saved.appendingPathComponent(photo.name) : saved
            #expect(try Data(contentsOf: file) == Data(TestValue.hello.utf8))
        }

        @Test("Saves of the same name that finish together all keep their file")
        func savesThatFinishTogetherAllKeepTheirFile() async throws {
            let folder = try temporaryFolder()
            let item = BrowseFixtures.file(TestFile.aPhoto, in: TestFolder.trip, kind: TestKind.photo, size: 5)
            let client = FilesClient()
                .with { $0.downloadItem = { _, _, _ in try Self.downloadedFile(TestValue.hello) } }
            let request = DownloadSaveRequest(item: item, target: .into(folder))
            let serverURL = serverURL

            let saved = try await withThrowingTaskGroup(of: URL.self) { group in
                for _ in 0 ..< Constants.savesAtOnce {
                    group.addTask {
                        try await MacDownloadSaving.save(request, serverURL: serverURL, filesClient: client) { _ in }
                    }
                }
                var saved: Set<URL> = []
                for try await url in group {
                    saved.insert(url)
                }
                return saved
            }

            #expect(saved.count == Constants.savesAtOnce)
            #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == Constants.savesAtOnce)
        }

        @Test("A server folder whose files differ only in case keeps every file on a volume that ignores case")
        func namesThatDifferOnlyInCaseAreAllSaved() async throws {
            let lower = BrowseFixtures.file(TestFile.aText, in: TestFolder.trip, kind: TestKind.text, size: 1)
            let upper = BrowseFixtures.file(
                TestFile.aText.uppercased(),
                in: TestFolder.trip,
                kind: TestKind.text,
                size: 1
            )
            let target = try temporaryFolder().appendingPathComponent(TestFolder.trip)
            let access = access
            let client = FilesClient().with {
                $0.browse = { _, path in BrowseResult(items: [lower, upper], access: access, path: path) }
                $0.downloadItem = { _, item, _ in try Self.downloadedFile(item.name) }
            }

            let saved = try await MacDownloadSaving.save(
                DownloadSaveRequest(item: BrowseFixtures.folder(TestFolder.trip), target: .replacing(target)),
                serverURL: serverURL,
                filesClient: client
            ) { _ in }

            let contents = try FileManager.default.contentsOfDirectory(at: saved, includingPropertiesForKeys: nil)
                .map { try String(contentsOf: $0, encoding: .utf8) }
            #expect(Set(contents) == [lower.name, upper.name])
        }

        @Test("A folder is recreated as a real folder tree with byte progress")
        func aFolderIsRecreatedAsARealFolderTreeWithByteProgress() async throws {
            let folder = BrowseFixtures.folder(TestFolder.trip)
            let photo = BrowseFixtures.file(TestFile.aPhoto, in: TestFolder.trip, kind: TestKind.photo, size: 6)
            let nested = BrowseFixtures.folder("Day1", in: TestFolder.trip)
            let note = BrowseFixtures.file("note.txt", in: "Trip/Day1", kind: TestKind.text, size: 4)
            let target = try temporaryFolder().appendingPathComponent(TestFolder.trip)
            let access = access
            let client = FilesClient().with {
                $0.browse = { _, path in
                    switch path {
                    case TestFolder.trip: BrowseResult(items: [photo, nested], access: access, path: path)
                    case "Trip/Day1": BrowseResult(items: [note], access: access, path: path)
                    default: BrowseResult(items: [], access: access, path: path)
                    }
                }
                $0
                    .downloadItem = { _, item, _ in
                        try Self.downloadedFile(item.name == TestFile.aPhoto ? TestValue.photo : "note")
                    }
            }
            let reported = LockIsolated<[TransferProgress]>([])

            _ = try await MacDownloadSaving.save(
                DownloadSaveRequest(item: folder, target: .replacing(target)), serverURL: serverURL, filesClient: client
            ) { update in reported.withValue { $0.append(update) } }

            #expect(try String(contentsOf: target.appendingPathComponent(TestFile.aPhoto), encoding: .utf8) == TestValue
                .photo)
            #expect(try String(contentsOf: target.appendingPathComponent("Day1/note.txt"), encoding: .utf8) == "note")
            #expect(reported.value.last == TransferProgress(receivedBytes: 10, expectedBytes: 10))
        }

        @Test("A failed folder save keeps the folder already there")
        func aFailedFolderSaveKeepsTheFolderAlreadyThere() async throws {
            let folder = BrowseFixtures.folder(TestFolder.trip)
            let photo = BrowseFixtures.file(TestFile.aPhoto, in: TestFolder.trip, kind: TestKind.photo, size: 1)
            let target = try temporaryFolder().appendingPathComponent(TestFolder.trip)
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            let kept = target.appendingPathComponent("keep.txt")
            try Data("keep".utf8).write(to: kept)
            let access = access
            let client = FilesClient().with {
                $0.browse = { _, path in BrowseResult(items: [photo], access: access, path: path) }
                $0.downloadItem = { _, _, _ in throw URLError(.networkConnectionLost) }
            }

            await #expect(throws: URLError(.networkConnectionLost)) {
                try await MacDownloadSaving.save(
                    DownloadSaveRequest(item: folder, target: .replacing(target)), serverURL: serverURL,
                    filesClient: client
                ) { _ in }
            }
            #expect(try String(contentsOf: kept, encoding: .utf8) == "keep")
        }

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

            await #expect(throws: FilesClientError.forbidden(message: nil)) {
                try await MacDownloadSaving.save(
                    DownloadSaveRequest(item: folder, target: .replacing(target)), serverURL: serverURL,
                    filesClient: client
                ) { _ in }
            }
            #expect(!FileManager.default.fileExists(atPath: target.path))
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
                    serverURL: serverURL, filesClient: client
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
    }
#endif
