import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSettings
@testable import FilesShared
import FilesSupport
import FilesSupportTestSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabFanOutTests: MainTabTestSupport {
    private nonisolated static let favorite = Favorite(
        id: "1", path: SampleName.photos, label: nil, icon: TestValue.starIcon, color: nil, position: 0,
        createdAt: MockDate.date,
        updatedAt: MockDate.date
    )

    private nonisolated static let download = LocalDownload(
        url: URL(fileURLWithPath: "/tmp/Documents/Downloads/report.pdf"), fileName: SampleName.reportPDF,
        size: 10, modifiedDate: MockDate.date
    )

    final class FanOutGates: Sendable {
        let rootListing = AsyncGate()
        let photosListing = AsyncGate()
        let shares = AsyncGate()
        let favoritesCalls = NumberedCalls(capacity: 3)
    }

    func installFanOutDependencies(_ deps: inout DependencyValues, gates: FanOutGates) {
        deps.filesClient.browse = { _, path in
            try await (path.isEmpty ? gates.rootListing : gates.photosListing).wait()
            return BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
        }
        deps.filesClient.favorites = { _ in
            try await gates.favoritesCalls.park()
            return []
        }
        deps.filesClient.serverFeatures = { _ in throw FilesClientError.offline }
        deps.filesClient.mySharedLinks = { _ in
            try await gates.shares.wait()
            return []
        }
        deps.filesClient.shareableUsers = { _ in [] }
    }

    func receiveReconnectWave(_ store: TestStoreOf<MainTabFeature>, pushedID: StackElementID) async {
        await store.receive(\.browse.pathStackRefreshRequested)
        await store.receive(\.sharedBrowse.pathStackRefreshRequested)
        await store.receive(\.favorites.refreshButtonTapped) {
            $0.favorites.phase = .loading
        }
        await store.receive(\.favorites.stack.refreshAllRequested)
        await store.receive(\.shared.refreshRequested) {
            $0.shared.phases[.byMe] = .loading
        }
        await store.receive(\.offline.autoSync)
        await store.receive(\.trash.refreshIfLoaded)
        await store.receive(\.browse.root.refreshButtonTapped) {
            $0.browse.root.phase = .loading
        }
        await store.receive(\.favorites.stack.path[id: pushedID].refreshButtonTapped) {
            $0.favorites.stack.path[id: pushedID]?.phase = .loading
        }
    }

    func receiveReconnectResponses(
        _ store: TestStoreOf<MainTabFeature>,
        gates: FanOutGates,
        pushedID: StackElementID
    ) async throws {
        try await gates.favoritesCalls.arrival(0)
        gates.favoritesCalls.release(0)
        await store.receive(\.favorites.favoritesResponse.success) {
            $0.favorites.phase = .loaded
        }
        gates.shares.open()
        await store.receive(\.shared.sharesResponse) {
            $0.shared.phases[.byMe] = .loaded
            $0.shared.dataSources[.byMe] = .live
        }
        await store.receive(\.shared.usersResponse)
        gates.rootListing.open()
        await store.receive(\.browse.root.itemsResponse.success) {
            $0.browse.root.phase = .loaded
            $0.browse.root.access = BrowseTestSupport.readOnlyAccess
        }
        await store.receive(\.browse.root.offline.availabilityRequested)
        await store.receive(\.browse.root.delegate.listingAnswered)
        try await gates.favoritesCalls.arrival(1)
        gates.photosListing.open()
        await store.receive(\.favorites.stack.path[id: pushedID].itemsResponse.success) {
            $0.favorites.stack.path[id: pushedID]?.phase = .loaded
            $0.favorites.stack.path[id: pushedID]?.access = BrowseTestSupport.readOnlyAccess
        }
        await store.receive(\.favorites.stack.path[id: pushedID].offline.availabilityRequested)
        await store.receive(\.favorites.stack.path[id: pushedID].delegate.listingAnswered)
        try await gates.favoritesCalls.arrival(2)
        gates.favoritesCalls.release(1)
        await store.receive(\.browse.root.favoritesResponse) {
            $0.browse.root.hasLoadedFavorites = true
        }
        gates.favoritesCalls.release(2)
        await store.receive(\.favorites.stack.path[id: pushedID].favoritesResponse) {
            $0.favorites.stack.path[id: pushedID]?.hasLoadedFavorites = true
        }
    }

    @Test("Coming back to the app refreshes the Browse root and checks the pinned folders")
    func appBecameActiveSyncsTheBrowseTabsPathStack() async {
        let store = makeStore { $0.serveEmptyFolders() }

        await store.send(.session(.delegate(.becameActive)))
        await store.receive(\.browse.pathStackRefreshRequested)
        await store.receive(\.sharedBrowse.pathStackRefreshRequested)
        await store.receive(\.favorites.stack.refreshAllRequested)
        await store.receive(\.uploads.appResumed)
        await store.receive(\.settings.preferences.loadPreferences)
        await store.receive(\.offline.autoSync)
        await store.receive(\.browse.root.refreshButtonTapped) {
            $0.browse.root.phase = .loading
        }
        await store.receive(\.settings.preferences.preferencesResponse.success) {
            $0.settings.filePreferences.preferencesPhase = .loaded
        }
        await store.receive(\.browse.root.itemsResponse.success) {
            $0.browse.root.phase = .loaded
            $0.browse.root.access = BrowseTestSupport.readOnlyAccess
        }
        await store.receive(\.browse.root.offline.availabilityRequested)
        await store.receive(\.browse.root.delegate.listingAnswered)
        await store.receive(\.browse.root.favoritesResponse) {
            $0.browse.root.hasLoadedFavorites = true
        }
    }

    @Test("Reconnecting reloads every tab, and the folder pushed in Favorites too, not just the Favorites root")
    func connectivityRestoredRefreshesTheFavoritesTabPushedStackNotJustItsRoot() async throws {
        let state = makeState {
            $0.favorites.stack.path.append(BrowseFeature.State(
                serverURL: serverURL,
                directoryPath: SampleName.photos,
                title: SampleName.photos
            ))
        }
        let pushedID = state.favorites.stack.path.ids[0]
        let gates = FanOutGates()
        let store = makeStore(state) { installFanOutDependencies(&$0, gates: gates) }

        await store.send(.session(.delegate(.connectivityRestored)))
        await receiveReconnectWave(store, pushedID: pushedID)

        try await receiveReconnectResponses(store, gates: gates, pushedID: pushedID)
    }

    @Test(
        "A favorite changed on either screen refreshes the Favorites tab",
        arguments: [
            Source(name: TestValue.fromBrowse, action: .browse(.delegate(.tab(.favoritesChanged)))),
            Source(name: TestValue.fromFavorites, action: .favorites(.delegate(.tab(.favoritesChanged)))),
        ]
    )
    func favoritesChangedRefreshesTheFavoritesTab(_ source: Source) async {
        let store = makeStore { $0.filesClient.favorites = { _ in [Self.favorite] } }

        await store.send(source.action)
        await store.receive(\.favorites.refreshButtonTapped) {
            $0.favorites.phase = .loading
        }
        await store.receive(\.favorites.favoritesResponse.success) {
            $0.favorites.phase = .loaded
            $0.favorites.favorites = [Self.favorite]
        }
        await store.receive(\.favorites.search.favoritesChanged) {
            $0.favorites.search.favoritePaths = [Self.favorite.path]
        }
        await store.receive(\.favorites.offlineAvailabilityComputed)
    }

    @Test(
        "Open Downloads from either screen switches to the Downloads tab and refreshes it",
        arguments: [
            Source(name: TestValue.fromBrowse, action: .browse(.delegate(.openDownloadsButtonTapped))),
            Source(name: TestValue.fromFavorites, action: .favorites(.delegate(.openDownloadsButtonTapped))),
        ]
    )
    func openDownloadsTappedSwitchesToTheDownloadsTabAndRefreshesIt(_ source: Source) async {
        let store = makeStore { $0.localDownloadStore.list = { _ in [Self.download] } }

        await store.send(source.action) {
            $0.selectedTab = .downloads
        }
        await store.receive(\.downloads.refreshButtonTapped) {
            $0.downloads.phase = .loading
        }
        await store.receive(\.downloads.downloadsResponse.success) {
            $0.downloads.phase = .loaded
            $0.downloads.downloads = [Self.download]
        }
        await store.receive(\.downloads.delegate)
        await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
        await store.receive(\.offlineManage.usagesLoaded)
    }

    @Test(
        "View in Shared from either screen opens Shared on the links I made and refreshes it",
        arguments: [
            Source(name: TestValue.fromBrowse, action: .browse(.delegate(.tab(.goToSharedTab)))),
            Source(name: TestValue.fromFavorites, action: .favorites(.delegate(.tab(.goToSharedTab)))),
        ]
    )
    func goToSharedTabSwitchesTabs(_ source: Source) async {
        let store = makeStore(makeState { $0.shared.segment = .withMe }) {
            $0.filesClient.mySharedLinks = { _ in [] }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(source.action) { $0.selectedTab = .shared }
        await store.receive(\.shared.byMeRefreshRequested) {
            $0.shared.segment = .byMe
            $0.shared.phases[.byMe] = .loading
        }
        await store.receive(\.shared.sharesResponse) {
            $0.shared.phases[.byMe] = .loaded
            $0.shared.dataSources[.byMe] = .live
        }
        await store.receive(\.shared.usersResponse)
    }
}
