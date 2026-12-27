import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// Tapping a pinned item in the Offline tab: a folder opens in place, a file opens in a preview from
/// the copy kept on the device, and what that preview asks goes up to the app shell.
@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabPinnedFileTests {
    private enum Constants {
        static let keptSize: Int64 = 2_048
    }

    /// The pinned photo as the preview opens it: the size and date its copy was kept with.
    private var keptPhoto: FileItem {
        FileItem(
            name: TestFile.aPhoto,
            path: SampleName.photos,
            dateModified: MockDate.date.addingTimeInterval(-600),
            size: Constants.keptSize,
            kind: TestKind.photo
        )
    }

    private func makeStore(_ state: OfflineTabFeature.State? = nil) -> TestStoreOf<OfflineTabFeature> {
        TestStore(initialState: state ?? OfflineTabFeature.State(serverURL: BrowseTestSupport.serverURL)) {
            OfflineTabFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.offlineFileStore = .inMemory(copyMetadata: [
                TestPath.photosPhoto: OfflineCopyMetadata(
                    dateModified: MockDate.date.addingTimeInterval(-600),
                    size: Constants.keptSize
                ),
            ])
        }
    }

    private func openPhoto(_ store: TestStoreOf<OfflineTabFeature>) async {
        await store.send(.pinnedItemButtonTapped(OfflinePinnedRoot(path: TestPath.photosPhoto, isDirectory: false)))
        await store.receive(\.pinnedFileButtonTapped)
        await store.receive(\.previewCover.opened) {
            var host = BrowseFeature.State.previewHost(
                for: keptPhoto,
                serverURL: BrowseTestSupport.serverURL,
                folderTitle: SampleName.photos
            )
            host.offline.offlineItemIDs = [TestPath.photosPhoto]
            host.offline.offlinePinnedItemIDs = [TestPath.photosPhoto]
            $0.previewCover.host = host
        }
        await store.receive(\.previewCover.host.rowButtonTapped)
        await store.receive(\.previewCover.host.preview.opened)
    }

    @Test("A pinned file opens in a preview of the copy kept on the device")
    func aPinnedFileOpensItsKeptCopy() async {
        let store = makeStore()

        await openPhoto(store)

        #expect(store.state.previewCover.host?.previewItem == keptPhoto)
        #expect(store.state.stack.path.isEmpty)
    }

    @Test("A pinned folder opens in place, not in a preview")
    func aPinnedFolderOpensInPlace() async {
        let store = makeStore()

        await store.send(.pinnedItemButtonTapped(OfflinePinnedRoot(path: SampleName.photos, isDirectory: true)))
        await store.receive(\.openFolderButtonTapped)
        await store.receive(\.stack.folderJumped) {
            var screen = BrowseFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                directoryPath: SampleName.photos,
                title: SampleName.photos
            )
            screen.isKeptOffline = true
            $0.stack.path[id: 0] = screen
        }
    }

    @Test("Closing the preview returns to the tab")
    func closingThePreviewReturnsToTheTab() async {
        let store = makeStore()
        await openPhoto(store)

        await store.send(.previewCover(.host(.presented(.previewDismissed))))
        await store.receive(.previewCover(.host(.presented(.preview(.dismissed))))) {
            $0.previewCover.host?.preview.previewItem = nil
        }
        await store.receive(.previewCover(.host(.presented(.preview(.delegate(.closed))))))
        await store.receive(.previewCover(.host(.presented(.delegate(.previewClosed))))) {
            $0.previewCover.host = nil
        }
    }

    @Test("Seeing the file's share links closes the preview and goes to Shared")
    func viewingSharesGoesToShared() async {
        let store = makeStore()
        await openPhoto(store)

        await store.send(.previewCover(.viewSharesButtonTapped)) {
            $0.previewCover.host = nil
        }
        await store.receive(.previewCover(.delegate(.goToSharedTab)))
        await store.receive(.delegate(.tab(.goToSharedTab)))
    }

    @Test("The preview knows its file is pinned, so it offers Remove from Offline")
    func thePreviewKnowsItsFileIsPinned() async {
        let store = makeStore()
        await openPhoto(store)

        #expect(store.state.previewCover.host?.offline.offlinePinnedItemIDs == [keptPhoto.id])
        #expect(store.state.previewCover.host?.offline.offlineItemIDs == [keptPhoto.id])
        #expect(store.state.previewCover.host?.access == nil, "Offered even before any folder access is known")
    }

    @Test("Remove from Offline in the preview asks first, then unpins and returns to the tab")
    func removingFromOfflineClosesThePreview() async {
        let store = makeStore()
        await openPhoto(store)

        await store.send(.previewCover(.host(.presented(.offlineToggleButtonTapped(keptPhoto)))))
        await store.receive(\.previewCover.host.presented.offline.removalRequested) {
            $0.previewCover.host?.offline.offlineRemoval = OfflineRemovalRequest(
                paths: [keptPhoto.id],
                names: [keptPhoto.name]
            )
        }
        await store
            .send(.previewCover(.host(.presented(.delegate(.tab(.offlineUnpinRequested(path: TestPath.photosPhoto)))))))
        await store.receive(.previewCover(.delegate(.offlineUnpinRequested(path: TestPath.photosPhoto))))
        await store.receive(.previewCover(.closeRequested)) {
            $0.previewCover.host = nil
        }
        await store.receive(.delegate(.tab(.offlineUnpinRequested(path: TestPath.photosPhoto))))
    }

    @Test("Downloading or saving it from the preview goes up to the shell")
    func previewRequestsGoUp() async {
        let store = makeStore()
        await openPhoto(store)

        await store.send(.previewCover(.host(.presented(.delegate(.tab(.downloadRequested([keptPhoto])))))))
        await store.receive(.previewCover(.delegate(.downloadRequested([keptPhoto]))))
        await store.receive(.delegate(.tab(.downloadRequested([keptPhoto]))))
        await store
            .send(.previewCover(.host(.presented(.delegate(.tab(.saveRequested([BrowseFixtures.saveRequest])))))))
        await store.receive(.previewCover(.delegate(.saveRequested([BrowseFixtures.saveRequest]))))
        await store.receive(.delegate(.tab(.saveRequested([BrowseFixtures.saveRequest]))))
    }

    @Test("Without a server nothing opens")
    func withoutAServerNothingOpens() async {
        let store = makeStore(OfflineTabFeature.State(serverURL: nil))

        await store.send(.pinnedItemButtonTapped(OfflinePinnedRoot(path: TestPath.photosPhoto, isDirectory: false)))
        await store.receive(\.pinnedFileButtonTapped)
    }
}
