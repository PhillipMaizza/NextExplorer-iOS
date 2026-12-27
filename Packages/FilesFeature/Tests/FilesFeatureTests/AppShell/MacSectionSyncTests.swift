import FilesSettings
import FilesSupportTestSupport
@testable import FilesTransfers
import TestUtils
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Localization
    import Testing

    @MainActor
    @Suite(.isolatedDependencies)
    struct MacSectionSyncTests {
        private let serverURL = BrowseTestSupport.serverURL
        private let user = User.janeDoeFixture

        private func makeStore(
            _ mutate: (inout MainTabFeature.State) -> Void = { _ in },
            configure: (inout DependencyValues) -> Void = { _ in }
        ) -> TestStoreOf<MainTabFeature> {
            var state = MainTabFeature.State(serverURL: serverURL, user: user)
            mutate(&state)
            return TestStore(initialState: state) {
                MainTabFeature()
            } withDependencies: {
                $0.date = .constant(MockDate.date)
                $0.uuid = .incrementing
                configure(&$0)
            }
        }

        // MARK: What counts as a change

        struct ChangeCase: Sendable, CustomTestStringConvertible {
            let name: String
            let action: BrowseFeature.Action
            let expected: FolderContentsChange?

            var testDescription: String {
                name
            }
        }

        private nonisolated static let item = FileItem(
            name: TestFile.aText,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 1,
            kind: TestKind.text
        )
        private nonisolated static let transferred = TransferResult(
            destination: TestFolder.docs,
            items: [.init(from: TestPath.otherAText, to: TestPath.docsAText)]
        )

        @Test(
            "A finished edit reloads its own folder in the other section, a move or undo reloads everything, a failure reloads nothing",
            arguments: [
                ChangeCase(
                    name: "rename",
                    action: .renameResponse(.success(.init(originalID: "Docs/b.txt", renamed: item))),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "new folder",
                    action: .newItem(.delegate(.created(item, opensEditor: false))),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "new file",
                    action: .newItem(.delegate(.created(item, opensEditor: true))),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "delete",
                    action: .delete(.delegate(.deleted(.init(removedIDs: [TestPath.docsAText])))),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "bulk delete",
                    action: .delete(.delegate(.bulkDeleted(.init(removedIDs: [TestPath.docsAText])))),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "extract",
                    action: .archive(.delegate(.extracted([item]))),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "compress",
                    action: .archive(.delegate(.compressed(item))),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "text save",
                    action: .preview(.textSaveResponse(
                        path: TestPath.docsAText,
                        result: .success(EditorText(TestValue.hello))
                    )),
                    expected: .folders([TestFolder.docs])
                ),
                ChangeCase(
                    name: "transfer",
                    action: .transfer(.delegate(.transferred(
                        .init(result: transferred, operation: .move, shouldClearClipboard: false),
                        sources: []
                    ))),
                    expected: .everything
                ),
                ChangeCase(
                    name: "undo",
                    action: .undoResponse(.success(FileUndoEntry(.created([])))),
                    expected: .everything
                ),
                ChangeCase(
                    name: "redo",
                    action: .redoResponse(.success(FileUndoEntry(.created([])))),
                    expected: .everything
                ),
                ChangeCase(name: "rename failure", action: .renameResponse(.failure(.offline)), expected: nil),
                ChangeCase(name: "delete failure", action: .delete(.delegate(.failed(.offline))), expected: nil),
                ChangeCase(name: "transfer failure", action: .transfer(.delegate(.failed(.offline))), expected: nil),
                ChangeCase(name: "undo failure", action: .undoResponse(.failure(.offline)), expected: nil),
                ChangeCase(name: "redo failure", action: .redoResponse(.failure(.offline)), expected: nil),
                ChangeCase(
                    name: "text save failure",
                    action: .preview(.textSaveResponse(path: TestPath.docsAText, result: .failure(.offline))),
                    expected: nil
                ),
                ChangeCase(name: "a refresh", action: .refreshButtonTapped, expected: nil),
            ]
        )
        func whichActionsChangeWhatTheOtherSectionShows(_ changeCase: ChangeCase) {
            #expect(BrowseFeature
                .folderContentsChange(after: changeCase.action, directoryPath: TestFolder.docs) == changeCase.expected)
        }

        // MARK: Browse and Favorites on the same folder

        @Test("A rename in Browse reloads the Favorites copy of that folder")
        func aRenameInBrowseReloadsTheFavoritesCopy() async {
            let renamed = FileItem(
                name: TestFile.bText,
                path: "",
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let store = makeStore()

            await store.send(.browse(.root(.renameResponse(.success(BrowseFeature.RenameResult(
                originalID: TestFile.aText,
                renamed: renamed
            )))))) {
                $0.browse.root.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(
                    renamed,
                    previousName: TestFile.aText
                ))] }
            }
            await store.receive(\.browse.root.delegate.contentsChanged)
            await store.receive(\.browse.root.delegate.renamed)
            await store.receive(\.favorites.stack.refreshRequested)
        }

        @Test("A failed change reloads nothing")
        func aFailedChangeReloadsNothing() async {
            let store = makeStore()

            await store.send(.browse(.root(.renameResponse(.failure(.offline))))) {
                $0.browse.root.fileActionErrorMessage = FilesClientError.offline.userMessage
                $0.browse.root.toast.raise(.warning(FilesClientError.offline.userMessage))
            }
        }

        @Test("A change in a pushed Favorites folder reloads the Browse screens showing that folder")
        func aChangeInAFavoritesFolderReloadsBrowse() async {
            let folder = BrowseFixtures.folder("New", in: TestFolder.docs)
            let pushed = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestFolder.docs,
                title: TestFolder.docs
            )
            var pushedID = StackElementID(0)
            let listing = AsyncGate()
            let store = makeStore {
                $0.favorites.stack.path.append(pushed)
                $0.browse.path.append(pushed)
                pushedID = $0.favorites.stack.path.ids[0]
            } configure: {
                $0.holdFolderListings([TestFolder.docs: listing])
            }
            let browseID = store.state.browse.path.ids[0]

            let created = BrowseFeature.Action.newItem(.delegate(.created(folder, opensEditor: false)))
            await store.send(.favorites(.stack(.path(.element(id: pushedID, action: created))))) {
                $0.favorites.stack.path[id: pushedID]?.items = [folder]
                $0.favorites.stack.path[id: pushedID]?.selectedItemIDs = [folder.id]
                $0.favorites.stack.path[id: pushedID]?.scrollTargetID = folder.id
                $0.favorites.stack.path[id: pushedID]?.$undoStack.withLock { $0 = [FileUndoEntry(.madeNew(folder))] }
                $0.favorites.stack.path[id: pushedID]?.createdFolderIDs = [folder.id]
            }
            await store.receive(\.favorites.stack.path[id: pushedID].delegate.contentsChanged)
            await store.receive(\.browse.refreshDirectory)
            await store.receive(\.browse.path[id: browseID].refreshButtonTapped) {
                $0.browse.path[id: browseID]?.phase = .loading
            }
            listing.open()
            await store.receive(\.browse.path[id: browseID].itemsResponse.success) {
                $0.browse.path[id: browseID]?.phase = .loaded
                $0.browse.path[id: browseID]?.access = BrowseTestSupport.readOnlyAccess
            }
            await store.receive(\.browse.path[id: browseID].offline.availabilityRequested)
            await store.receive(\.browse.path[id: browseID].delegate.listingAnswered)
            await store.receive(\.browse.path[id: browseID].favoritesResponse) {
                $0.browse.path[id: browseID]?.hasLoadedFavorites = true
            }
        }

        @Test("Finished uploads reload each changed folder in every section")
        func finishedUploadsReloadEachChangedFolder() async {
            let store = makeStore()

            await store.send(.uploads(.delegate(.queueFinished(UploadsFeature.FinishSummary(
                uploadedCount: 2, failedCount: 0, lastDestination: TestFolder.docs, changedPaths: [
                    TestFolder.docs,
                    TestFolder.archive,
                ]
            )))))
            await store.receive(\.transfers.uploadsFinished) {
                $0.transfers.uploadToast = TransfersFeature.UploadToast(
                    message: L10n.Uploads.completeMany(2),
                    openDestination: TestFolder.docs
                )
            }
            await store.receive(\.browse.refreshDirectory)
            await store.receive(\.sharedBrowse.refreshDirectory)
            await store.receive(\.favorites.stack.refreshRequested)
            await store.receive(\.browse.refreshDirectory)
            await store.receive(\.sharedBrowse.refreshDirectory)
            await store.receive(\.favorites.stack.refreshRequested)
            await store.receive(\.offline.uploadsLanded)
        }

        @Test("An upload that changed nothing reloads nothing")
        func anUploadThatChangedNothingReloadsNothing() async {
            let store = makeStore()

            await store.send(.uploads(.delegate(.queueFinished(UploadsFeature.FinishSummary(
                uploadedCount: 0, failedCount: 1, lastDestination: TestFolder.docs, changedPaths: []
            )))))
            await store.receive(\.transfers.uploadsFinished)
        }

        // MARK: Saves

        @Test("A save requested from Browse goes to the download queue and runs against the chosen target")
        func savesGoToTheDownloadQueue() async throws {
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let target = URL(fileURLWithPath: TestPath.tmp)
            let started = AsyncGate()
            let flushed = LockIsolated(0)
            let store = makeStore(configure: {
                $0.filesClient.flushDownloadConnections = { flushed.withValue { $0 += 1 } }
                $0.filesClient.downloadItem = { _, _, _ in
                    started.open()
                    try await suspendUntilCancelled()
                    throw CancellationError()
                }
            })

            let request = DownloadSaveRequest(item: item, target: .into(target))
            await store.send(.browse(.delegate(.tab(.saveRequested([request])))))
            await store.receive(\.downloadQueue.enqueueSaves) {
                $0.downloadQueue.jobs = [DownloadQueueFeature.DownloadJob(
                    id: UUID(0), item: item, status: .queued, saveTarget: .into(target)
                )]
            }
            await store.receive(\.downloadQueue.startNextIfIdle) {
                $0.downloadQueue.jobs[id: UUID(0)]?.status = .running
                $0.downloadQueue.jobs[id: UUID(0)]?.startedAt = MockDate.date
            }
            await store.receive(\.transfers.queueActivityChanged)
            try await started.wait()
            await store.send(.downloadQueue(.cancelAllButtonTapped)) {
                $0.downloadQueue.jobs = []
            }
            await store.receive(\.downloadQueue.delegate.queueEmptied)
            await store.receive(\.transfers.queueActivityChanged)
            await store.receive(\.transfers.queueEmptied)
            await store.finish()
            #expect(flushed.value == 1)
        }

        struct SavedToast: Sendable {
            let count: Int
            let message: String
        }

        private nonisolated static let savedToasts = [
            SavedToast(count: 1, message: L10n.Browse.downloadSavedTo("Desktop")),
            SavedToast(count: 3, message: L10n.Browse.downloadSavedAllTo(3, "Desktop")),
        ]

        @Test(
            "A finished save names the folder it landed in, so Show in Finder can reveal it",
            arguments: savedToasts
        )
        func aFinishedSaveConfirmsWhereItLandedInFinder(_ toast: SavedToast) async {
            let savedURL = URL(fileURLWithPath: TestPath.desktopReportPDF)
            let store = makeStore()

            await store.send(.downloadQueue(.delegate(.queueFinished(DownloadQueueFeature.FinishSummary(
                savedCount: toast.count, failedCount: 0, lastSavedURL: savedURL
            )))))
            await store.receive(\.transfers.downloadsFinished) {
                $0.transfers.lastSavedDownloadURL = savedURL
                $0.transfers.downloadToast = toast.message
            }
        }
    }
#endif
