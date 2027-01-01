import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabDelegateForwardingTests: MainTabTestSupport {
    @Test("Restoring from the trash refreshes the Browse folder stack")
    func aRestoreRefreshesBrowse() async {
        let store = makeStore {
            $0.filesClient = FilesClient.previewValue
            $0.filesClient.browse = { _, path in
                BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: path)
            }
        }

        await store.send(.trash(.delegate(.restored)))
        await store.receive(\.browse.pathStackRefreshRequested)
        await store.receive(\.browse.root.refreshButtonTapped) { $0.browse.root.phase = .loading }
        await store.receive(\.browse.root.serverFeaturesResponse) { $0.browse.root.serverFeatures = .userVolumes }
        await store.receive(\.browse.root.delegate.serverFeaturesLoaded)
        await store.receive(\.browse.root.folderSizes.modeAdopted)
        await store.receive(\.browse.root.itemsResponse) {
            $0.browse.root.phase = .loaded
            $0.browse.root.access = BrowseTestSupport.fullAccess
        }
        await store.receive(\.browse.root.offline.availabilityRequested)
        await store.receive(\.browse.root.delegate.listingAnswered)
        await store.receive(\.browse.root.favoritesResponse) {
            $0.browse.root.favoritePaths = [SampleName.documents]
            $0.browse.root.hasLoadedFavorites = true
        }
    }

    @Test("Settings tells the hub when a requirement to sign in changes, and the hub tells the app")
    func requireSignInChangesGoUp() async {
        let store = makeStore()
        let change = RequireSignIn()

        await store.send(.settings(.delegate(.requireSignInChanged(accountID: "a", change))))
        await store.receive(\.delegate.requireSignInChanged)
    }

    @Test("Settings Cancel stops the offline download")
    func settingsCancelReachesTheOfflineChild() async {
        let store = makeStore()

        await store.send(.settings(.delegate(.offline(.cancelOfflineDownload))))
        await store.receive(\.offline.cancelButtonTapped)
    }

    @Test("Settings Remove Offline Files removes every offline file")
    func settingsRemoveReachesTheOfflineChild() async {
        let store = makeStore()

        await store.send(.settings(.delegate(.offline(.removeOfflineFiles))))
        await store.receive(\.offline.removeAllOfflineButtonTapped)
    }

    @Test("Roots removed in Settings reach the offline child")
    func settingsRootsRemovedReachTheOfflineChild() async {
        let store = makeStore()

        await store.send(.settings(.delegate(.offline(.offlineRootsRemoved))))
        await store.receive(\.offline.pinnedRootsRemoved)
    }

    @Test("Settings Sync Again asks the offline child to sync")
    func settingsResyncReachesTheOfflineChild() async {
        let state = makeState { $0.offline.$progress.withLock { $0.phase = .downloading } }
        let store = makeStore(state)

        await store.send(.settings(.delegate(.offline(.resyncOffline))))
        await store.receive(\.offline.resyncButtonTapped)
    }

    @Test("Open Download Queue in Settings shows the downloads sheet")
    func settingsOpensTheDownloadQueue() async {
        let store = makeStore()

        await store.send(.settings(.delegate(.offline(.openDownloadQueue))))
        await store.receive(\.transfers.transferSheetPresented) {
            $0.transfers.transferSheet = .downloads
        }
    }

    #if os(macOS)
        @Test("Open Trash from any section switches to the Trash tab", arguments: [
            MainTabFeature.Action.browse(.delegate(.openTrashButtonTapped)),
            .sharedBrowse(.delegate(.openTrashButtonTapped)),
            .favorites(.delegate(.openTrashButtonTapped)),
            .downloads(.delegate(.openTrashButtonTapped)),
        ])
        func openTrashSwitchesToTheTrashTab(action: MainTabFeature.Action) async {
            let store = makeStore()

            await store.send(action)
            await store.receive(\.tabSelected) { $0.selectedTab = .trash }
            await store.receive(\.trash.refreshIfLoaded)
        }
    #endif
}
