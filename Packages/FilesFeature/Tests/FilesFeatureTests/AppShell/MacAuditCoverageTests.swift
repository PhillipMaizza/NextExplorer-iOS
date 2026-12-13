import CoreModels
@testable import FilesSettings
import FilesSupportTestSupport
import TestUtils
#if os(macOS)
    import AppKit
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
    struct MacAuditCoverageTests {
        private let serverURL = BrowseTestSupport.serverURL

        @Test("An invalid name from an in place rename says why and asks nothing")
        func anInvalidNameFromAnInPlaceRenameSaysWhyAndAsksNothing() async {
            let item = FileItem(
                name: SampleName.reportPDF,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.pdf
            )
            var state = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestFolder.docs,
                title: TestFolder.docs
            )
            state.renameSheetItem = item
            let store = TestStore(initialState: state) {
                BrowseFeature()
            }

            await store.send(.renameConfirmed("a/b.pdf")) {
                $0.renameSheetItem = nil
                $0.fileActionErrorMessage = L10n.Browse.nameErrorSeparators
                $0.toast.raise(.warning(L10n.Browse.nameErrorSeparators))
            }
        }

        private func searchPreview() -> FavoritesFeature.State {
            var state = FavoritesFeature.State(serverURL: serverURL)
            state.previewCover.host = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: TestFolder.docs,
                title: TestFolder.docs
            )
            return state
        }

        @Test("Deleting the file of a search preview closes it and searches again")
        func deletingTheFileOfASearchPreviewClosesItAndSearchesAgain() async {
            let store = TestStore(initialState: searchPreview()) {
                FavoritesFeature()
            }

            await store
                .send(.previewCover(.host(.presented(.delete(.deleteResponse(.success(
                    BrowseFeature
                        .DeleteResult(removedIDs: [TestPath.docsAText])
                )))))))
            await store.receive(\.previewCover.host.presented.delete.delegate.deleted)
            await store.receive(\.previewCover.host.presented.delegate.contentsChanged)
            await store.receive(.previewCover(.host(.presented(.delegate(.removed))))) {
                $0.previewCover.host = nil
            }
            await store.receive(.previewCover(.delegate(.removed)))
            await store.receive(\.search.searchRetryButtonTapped)
        }

        @Test("Renaming the file of a search preview keeps the preview and refreshes the results behind it")
        func renamingTheFileOfASearchPreviewRefreshesTheResults() async {
            let renamed = FileItem(
                name: TestFile.bText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let store = TestStore(initialState: searchPreview()) {
                FavoritesFeature()
            }

            await store.send(.previewCover(.host(.presented(.renameResponse(.success(BrowseFeature.RenameResult(
                originalID: TestPath.docsAText,
                renamed: renamed
            ))))))) {
                $0.previewCover.host?.$undoStack.withLock { $0 = [FileUndoEntry(.renamed(
                    renamed,
                    previousName: TestFile.aText
                ))] }
            }
            await store.receive(\.previewCover.host.presented.delegate.contentsChanged)
            await store.receive(.previewCover(.host(.presented(.delegate(.renamed)))))
            await store.receive(.previewCover(.delegate(.renamed)))
            await store.receive(\.search.searchRetryButtonTapped)
        }

        struct TransferEdge: Sendable {
            let old: Int
            let new: Int
            let didStart: Bool
            let didDrain: Bool
        }

        @Test(
            "Transfer notifications fire once when a queue starts and once when it drains",
            arguments: [
                TransferEdge(old: 0, new: 2, didStart: true, didDrain: false),
                TransferEdge(old: 1, new: 2, didStart: false, didDrain: false),
                TransferEdge(old: 2, new: 1, didStart: false, didDrain: false),
                TransferEdge(old: 1, new: 0, didStart: false, didDrain: true),
                TransferEdge(old: 0, new: 0, didStart: false, didDrain: false),
            ]
        )
        func transferNotificationsFireOnceWhenAQueueDrains(_ edge: TransferEdge) {
            #expect(MainTabFeature.didStart(old: edge.old, new: edge.new) == edge.didStart)
            #expect(MainTabFeature.didDrain(old: edge.old, new: edge.new) == edge.didDrain)
        }

        struct DockStep: Sendable {
            let fraction: Double
            let stepped: Double
        }

        @Test(
            "The Dock bar moves in whole percents",
            arguments: [
                DockStep(fraction: 0.123_4, stepped: 0.12),
                DockStep(fraction: 0.125_1, stepped: 0.13),
                DockStep(fraction: 1, stepped: 1),
            ]
        )
        func theDockBarMovesInWholePercents(_ step: DockStep) {
            #expect(MacDockUploadStatus.stepped(step.fraction) == step.stepped)
        }

        @Test("A gallery page never decodes past the Mac cap")
        func aGalleryPageNeverDecodesPastTheMacCap() {
            #expect(ImageGalleryPage.decodeTarget(screenLongSide: 1_440, scale: 2) == 5_760)
            let capped = ImageGalleryPage.decodeTarget(screenLongSide: 3_008, scale: 2)
            #expect(capped == ImageGalleryPage.maxDecodePixelDimension)
        }

        @Test("Syntax highlighting stays the same once its queries are cached")
        func syntaxHighlightingStaysTheSameOnceItsQueriesAreCached() throws {
            let language = try #require(MacSyntaxLanguage.forKind(TestKind.json))
            let sample = try FilesFeatureFixture.highlighterSample.string()
            let first = MacSyntaxHighlighter.spans(for: sample, language: language)
            let second = MacSyntaxHighlighter.spans(for: sample, language: language)
            #expect(!first.isEmpty)
            #expect(first.map(\.range) == second.map(\.range))
        }

        @Test("Esc in the editor closes the preview instead of completing a word")
        func escInTheEditorClosesThePreviewInsteadOfCompletingAWord() {
            let coordinator = CodeEditorView.Coordinator(text: .constant(""))
            let closed = LockIsolated(0)
            coordinator.onEscape = { closed.withValue { $0 += 1 } }
            let textView = NSTextView()

            #expect(coordinator.textView(textView, doCommandBy: #selector(NSResponder.cancelOperation(_:))))
            #expect(!coordinator.textView(textView, doCommandBy: #selector(NSResponder.insertNewline(_:))))
            #expect(closed.value == 1)
        }

        @Test("Quitting asks only while an upload or download runs")
        func quittingAsksOnlyWhileAnUploadOrDownloadRuns() {
            let user = User.jdoeFixture
            var state = MainTabFeature.State(serverURL: serverURL, user: user)
            #expect(!state.hasTransfersInFlight)
            let item = FileItem(
                name: TestFile.aText,
                path: "",
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            state.downloadQueue.jobs.append(DownloadQueueFeature.DownloadJob(
                id: UUID(0),
                item: item,
                status: .running
            ))
            #expect(state.hasTransfersInFlight)
            state.downloadQueue.jobs[id: UUID(0)]?.status = .completed
            #expect(!state.hasTransfersInFlight)
        }

        @Test("Leaving an admin pane releases it so it loads fresh next time")
        func leavingAnAdminPaneReleasesItSoItLoadsFreshNextTime() async {
            let admin = User(id: "1", username: TestRole.admin, email: nil, displayName: nil, roles: [UserRole.admin])
            var state = SettingsFeature.State(serverURL: serverURL, user: admin)
            state.admin.userManagement = UserManagementFeature.State(serverURL: serverURL, currentUserID: "1")
            state.admin.serverDetails = ServerDetailsFeature.State(serverURL: serverURL, branding: Branding())
            let store = TestStore(initialState: state) {
                SettingsFeature()
            }

            await store.send(.admin(.paneLeft(.users))) {
                $0.admin.userManagement = nil
            }
            await store.send(.admin(.paneLeft(.server))) {
                $0.admin.serverDetails = nil
            }
            await store.send(.admin(.paneLeft(.thumbnails)))
        }

        @Test("A save requested from a search preview reaches the app shell")
        func savesFromASearchPreviewReachTheAppShell() async {
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let request = DownloadSaveRequest(item: item, target: .into(URL(fileURLWithPath: TestPath.tmp)))
            let store = TestStore(initialState: searchPreview()) { FavoritesFeature() }

            await store.send(.previewCover(.host(.presented(.delegate(.saveRequested([request]))))))
            await store.receive(.previewCover(.delegate(.saveRequested([request]))))
            await store.receive(.delegate(.saveRequested([request])))
        }
    }
#endif
