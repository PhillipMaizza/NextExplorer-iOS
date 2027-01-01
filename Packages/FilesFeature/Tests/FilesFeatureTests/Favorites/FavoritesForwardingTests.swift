import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FavoritesForwardingTests: FavoritesTestSupport {
    private func store(_ state: FavoritesFeature.State? = nil) -> TestStoreOf<FavoritesFeature> {
        TestStore(initialState: state ?? FavoritesFeature.State(serverURL: serverURL)) { FavoritesFeature() }
    }

    private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)

    @Test("A folder opened from Favorites passes Open Trash up to the tab bar")
    func openTrashGoesUp() async {
        let store = store()

        await store.send(.stack(.delegate(.browse(.openTrashButtonTapped))))
        await store.receive(.delegate(.openTrashButtonTapped))
    }

    @Test("A folder opened from Favorites passes its download, pin and unpin requests up")
    func transferRequestsGoUp() async {
        let store = store()

        await store.send(.stack(.delegate(.browse(.tab(.downloadRequested([report]))))))
        await store.receive(.delegate(.tab(.downloadRequested([report]))))
        await store.send(.stack(.delegate(.browse(.tab(.offlinePinRequested([report]))))))
        await store.receive(.delegate(.tab(.offlinePinRequested([report]))))
        await store.send(.stack(.delegate(.browse(.tab(.offlineUnpinRequested(path: report.id))))))
        await store.receive(.delegate(.tab(.offlineUnpinRequested(path: report.id))))
    }

    @Test("Tapping a folder in the search results opens it on the Favorites stack")
    func aFolderResultIsPushed() async {
        let result = SearchResultItem(
            name: SampleName.photos,
            path: "",
            kind: SearchResultItem.directoryKind
        )
        let store = store()

        await store.send(.searchResultButtonTapped(result))
        await store.receive(\.stack.folderPushed) {
            $0.stack.path[id: 0] = BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: result.id,
                title: result.name
            )
        }
    }

    @Test("A removal that removed nothing says so for one favorite and for several", arguments: [
        (1, L10n.Favorites.removeFailedCount(1)),
        (3, L10n.Favorites.removeFailedCount(3)),
    ])
    func aFailedBulkRemoveSaysWhy(attempted: Int, message: String) async {
        var state = FavoritesFeature.State(serverURL: serverURL)
        state.isSelecting = true
        state.selectedFavoriteIDs = ["1"]
        let store = store(state)

        await store.send(.bulkRemoveResponse(removedPaths: [], attempted: attempted)) {
            $0.actionErrorMessage = message
            $0.isSelecting = false
            $0.selectedFavoriteIDs = []
        }
    }
}
