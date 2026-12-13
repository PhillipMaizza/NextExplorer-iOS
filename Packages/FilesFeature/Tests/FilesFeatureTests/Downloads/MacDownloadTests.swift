import CoreModels
import FilesSupportTestSupport
import TestUtils
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Localization
    import NetworkClient
    import Testing

    @MainActor
    @Suite(.isolatedDependencies)
    struct MacDownloadTests {
        let serverURL = BrowseTestSupport.serverURL
        let access = BrowseTestSupport.fullAccess

        func screen(_ path: String, title: String) -> BrowseFeature.State {
            var state = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title)
            state.access = access
            return state
        }

        func temporaryFolder() throws -> URL {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name(), isDirectory: true)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return url
        }

        /// What `downloadItem` hands back: a fresh temporary file the caller moves away.
        nonisolated static func downloadedFile(_ contents: String) throws -> URL {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
            try Data(contents.utf8).write(to: url)
            return url
        }

        @Test("Cancelling the save panel queues nothing")
        func cancellingTheSavePanelQueuesNothing() async {
            let item = FileItem(
                name: SampleName.reportPDF,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 10,
                kind: TestKind.pdf
            )
            let suggested = LockIsolated<[String]>([])
            let store = TestStore(initialState: screen(TestFolder.docs, title: TestFolder.docs)) {
                BrowseFeature()
            } withDependencies: {
                $0.saveLocationPicker.chooseFile = { name in
                    suggested.withValue { $0.append(name) }
                    return nil
                }
            }

            await store.send(.downloadButtonTapped(item))
            await store.finish()

            #expect(suggested.value == [SampleName.reportPDF])
        }

        @Test("A chosen place goes to the download queue without blocking file actions")
        func aChosenPlaceGoesToTheDownloadQueueWithoutBlockingFileActions() async throws {
            let item = FileItem(
                name: SampleName.reportPDF,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 10,
                kind: TestKind.pdf
            )
            let target = try temporaryFolder().appendingPathComponent("Saved report.pdf")
            let store = TestStore(initialState: screen(TestFolder.docs, title: TestFolder.docs)) {
                BrowseFeature()
            } withDependencies: {
                $0.saveLocationPicker.chooseFile = { _ in target }
            }

            await store.send(.downloadButtonTapped(item))
            await store.receive(.delegate(.saveRequested([DownloadSaveRequest(
                item: item,
                target: .replacing(target)
            )])))
        }

        @Test("Several items go into the picked folder")
        func severalItemsGoIntoThePickedFolder() async throws {
            let first = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let second = FileItem(
                name: TestFile.bText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let folder = try temporaryFolder()
            var state = screen(TestFolder.docs, title: TestFolder.docs)
            state.items = [first, second]
            state.isSelecting = true
            state.selectedItemIDs = [first.id, second.id]
            let store = TestStore(initialState: state) {
                BrowseFeature()
            } withDependencies: {
                $0.saveLocationPicker.chooseFolder = { folder }
            }

            await store.send(.bulkDownloadButtonTapped) {
                $0.isSelecting = false
                $0.selectedItemIDs = []
            }
            await store.receive(.delegate(.saveRequested([
                DownloadSaveRequest(item: first, target: .into(folder)),
                DownloadSaveRequest(item: second, target: .into(folder)),
            ])))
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
            #expect(contained.lastPathComponent == "escape.txt")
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

            await #expect(throws: (any Error).self) {
                try await MacDownloadSaving.save(
                    DownloadSaveRequest(item: folder, target: .replacing(target)), serverURL: serverURL,
                    filesClient: client
                ) { _ in }
            }
            #expect(try String(contentsOf: kept, encoding: .utf8) == "keep")
        }
    }

#endif
