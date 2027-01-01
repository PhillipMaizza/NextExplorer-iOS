import CoreModels
import FilesSupportTestSupport
import TestUtils
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    @testable import FilesPreview
    import Foundation
    import Localization
    import Testing

    @MainActor
    @Suite(.isolatedDependencies)
    struct MacSecondPassTests {
        private let serverURL = BrowseTestSupport.serverURL

        // MARK: Rows dragged in from another window

        private func dropTarget(canWrite: Bool = true) -> BrowseFeature.State {
            var state = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestFolder.docs,
                title: TestFolder.docs
            )
            state.access = canWrite ? BrowseTestSupport.fullAccess : BrowseTestSupport.readOnlyAccess
            state.items = [FileItem(
                name: TestFile.bText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )]
            return state
        }

        func installRecordedTransfer(
            _ deps: inout DependencyValues,
            transferred: LockIsolated<[String]>,
            transfer: AsyncGate
        ) {
            deps.filesClient.transferItems = { _, items, destination, operation, _ in
                transferred
                    .withValue {
                        $0.append("\(items.map(\.id).joined(separator: ",")) \(destination) \(operation)")
                    }
                try await transfer.wait()
                return TransferResult(
                    destination: destination,
                    items: [.init(from: "Other/a.txt", to: TestPath.docsAText)]
                )
            }
        }

        func receiveMove(
            _ store: TestStoreOf<BrowseFeature>,
            moved: FileItem,
            from other: String,
            alreadyHere: FileItem
        ) async {
            await store.receive(\.transfer.transferResponse.success) {
                $0.isPerformingFileAction = false
                $0.transfer.phase = .idle
                $0.$undoStack.withLock {
                    $0 = [FileUndoEntry(.moved([FileUndoEntry.MovedItem(item: moved, originalParent: other)]))]
                }
            }
            await store.receive(\.transfer.delegate.transferred) {
                $0.items = [alreadyHere, moved]
                $0.selectedItemIDs = [moved.id]
                $0.scrollTargetID = moved.id
                $0.awaitedArrivalIDs = [TestPath.docsAText]
                $0.arrivalChecksLeft = 3
            }
            await store.receive(.delegate(.directoryContentsChanged))
            await store.receive(.delegate(.contentsChanged(.everything)))
        }

        @Test("Rows from another window move into this folder, but rows already here or the folder itself do not")
        func rowsFromAnotherWindowMoveHereButNotOntoThemselves() async {
            let other = TestFolder.capitalOther
            let elsewhere = BrowseFixtures.file(TestFile.aText, in: other, kind: TestKind.text, size: 1)
            let alreadyHere = BrowseFixtures.file(TestFile.bText, in: TestFolder.docs, kind: TestKind.text, size: 1)
            let parent = BrowseFixtures.folder(TestFolder.docs)
            let moved = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs, kind: TestKind.text, size: 1)
            let transferred = LockIsolated<[String]>([])
            let transfer = AsyncGate()
            let store = TestStore(initialState: dropTarget()) {
                BrowseFeature()
            } withDependencies: {
                installRecordedTransfer(&$0, transferred: transferred, transfer: transfer)
            }

            await store.send(.itemsDroppedFromOtherWindow(
                [elsewhere, alreadyHere, parent],
                destination: TestFolder.docs
            ))
            await store.receive(\.transfer.run) {
                $0.isPerformingFileAction = true
                $0.transfer.phase = .running(BrowseFeature.TransferRetry(
                    items: [elsewhere], destination: TestFolder.docs, operation: .move, shouldClearClipboard: false,
                    resolution: .keepBoth, itemsToReplace: []
                ), progress: 0)
            }
            transfer.open()
            await receiveMove(store, moved: moved, from: other, alreadyHere: alreadyHere)

            #expect(transferred.value == ["Other/a.txt Docs move"])
        }

        struct NothingToMove: Sendable, CustomTestStringConvertible {
            let name: String
            let dropped: [FileItem]
            let destination: String
            let canWrite: Bool

            var testDescription: String {
                name
            }
        }

        @Test(
            "A drop that leaves nothing to move, or that this folder may not receive, transfers nothing",
            arguments: [
                NothingToMove(
                    name: "a row already in the folder",
                    dropped: [FileItem(
                        name: TestFile.bText,
                        path: TestFolder.docs,
                        dateModified: MockDate.date,
                        size: 1,
                        kind: TestKind.text
                    )],
                    destination: TestFolder.docs, canWrite: true
                ),
                NothingToMove(
                    name: "the folder onto itself",
                    dropped: [FileItem(
                        name: TestFolder.docs,
                        path: "",
                        dateModified: MockDate.date,
                        size: 0,
                        kind: FileItem.directoryKind
                    )],
                    destination: TestFolder.docs, canWrite: true
                ),
                NothingToMove(
                    name: "a folder into its own subfolder",
                    dropped: [FileItem(
                        name: TestFolder.docs,
                        path: "",
                        dateModified: MockDate.date,
                        size: 0,
                        kind: FileItem.directoryKind
                    )],
                    destination: "Docs/Sub", canWrite: true
                ),
                NothingToMove(
                    name: "a folder that is not writable",
                    dropped: [FileItem(
                        name: TestFile.aText,
                        path: TestFolder.capitalOther,
                        dateModified: MockDate.date,
                        size: 1,
                        kind: TestKind.text
                    )],
                    destination: TestFolder.docs, canWrite: false
                ),
            ]
        )
        func aDropWithNothingToMoveTransfersNothing(_ drop: NothingToMove) async {
            let store = TestStore(initialState: dropTarget(canWrite: drop.canWrite)) {
                BrowseFeature()
            }

            await store.send(.itemsDroppedFromOtherWindow(drop.dropped, destination: drop.destination))
        }

        // MARK: Search results

        @Test("View in Shared from a search preview closes it and switches tab")
        func viewInSharedFromASearchPreviewClosesItAndSwitchesTab() async {
            var state = FavoritesFeature.State(serverURL: serverURL)
            state.previewCover.host = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestFolder.docs,
                title: TestFolder.docs
            )
            let store = TestStore(initialState: state) {
                FavoritesFeature()
            }

            await store.send(.previewCover(.viewSharesButtonTapped)) {
                $0.previewCover.host = nil
            }
            await store.receive(.previewCover(.delegate(.goToSharedTab)))
            await store.receive(.delegate(.goToSharedTab))
        }
    }

    /// `MacOpenWithCopy.make` writes under the shared `Library/Caches/PreviewCache`, which
    /// `PreviewCacheStoreTests` wipes, so these tests join the same serialized gate. Inside the suite the two
    /// tests touch separate folders, so they need no ordering of their own.
    @Suite(.isolatedDependencies, SerializedPreviewCacheAccess())
    struct MacOpenWithCopyTests {
        @Test("Open With copies older than a day are removed, newer ones stay")
        func openWithCopiesOlderThanADayAreRemoved() throws {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name(), isDirectory: true)
            let fresh = root.appendingPathComponent(TestValue.fresh, isDirectory: true)
            let stale = root.appendingPathComponent(TestValue.stale, isDirectory: true)
            try FileManager.default.createDirectory(at: fresh, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: stale, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: root) }
            for directory in [fresh, stale] {
                try FileManager.default.setAttributes(
                    [.modificationDate: MockDate.date, .creationDate: MockDate.date],
                    ofItemAtPath: directory.path
                )
            }

            MacOpenWithCopy.removeStaleCopies(
                in: root,
                now: MockDate.date.addingTimeInterval(MacOpenWithCopy.staleCopyLifetime / 2)
            )
            #expect(FileManager.default.fileExists(atPath: stale.path))
            MacOpenWithCopy.removeStaleCopies(
                in: root,
                now: MockDate.date.addingTimeInterval(MacOpenWithCopy.staleCopyLifetime + 60)
            )
            #expect(!FileManager.default.fileExists(atPath: stale.path))
            #expect(!FileManager.default.fileExists(atPath: fresh.path))
        }

        @Test("An Open With copy takes the file's own name, is locked, and leaves the source alone")
        func openWithCopiesAreLockedAndLeaveTheSourceAlone() async throws {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name(), isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            let source = folder.appendingPathComponent("hash-named-blob")
            try Data(TestValue.hello.utf8).write(to: source)

            let copy = try await MacOpenWithCopy.make(from: source, named: "../report.pdf")
            defer { try? FileManager.default.removeItem(at: copy.deletingLastPathComponent()) }

            #expect(copy.lastPathComponent == SampleName.reportPDF)
            #expect(copy.path.contains("/PreviewCache/\(MacOpenWithCopy.directoryName)/"))
            #expect(!FileManager.default.isWritableFile(atPath: copy.path))
            #expect(FileManager.default.isWritableFile(atPath: source.path))
            #expect(try String(contentsOf: copy, encoding: .utf8) == TestValue.hello)
        }
    }
#endif
