import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
@testable import FilesShared
@testable import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// A late response after an account switch must land in the account that asked for it. The scope
/// source is injected and flipped between creating a feature and its response; the process wide
/// `CacheAccountScope` is never touched.
@Suite(.isolatedDependencies)
@MainActor
struct CacheScopeCaptureTests {
    private enum Fixture {
        static let server = URL(fileURLWithPath: "/")
        static let timestamp = MockDate.date
    }

    private func scopeSource(_ box: LockIsolated<String>) -> CacheScopeClient {
        var client = CacheScopeClient.testValue
        client.current = { box.value }
        return client
    }

    private func favorite() -> Favorite {
        Favorite(
            id: "f1", path: TestFolder.docs, label: nil, icon: TestValue.folder, color: nil, position: 0,
            createdAt: Fixture.timestamp, updatedAt: Fixture.timestamp
        )
    }

    @Test
    func preferencesAnsweredAfterAnAccountSwitchNeverReachTheNextAccount() async {
        let box = LockIsolated(TestAccountID.alice)
        let answer = AsyncGate()
        let state = SettingsFeature.State(serverURL: Fixture.server, user: User.janeDoeFixture)
        state.$preferences.withLock { $0 = UserPreferences() }
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.cacheScope = scopeSource(box)
            $0.filesClient.fetchPreferences = { _ in
                try await answer.wait()
                return UserPreferences(shouldShowHiddenFiles: true)
            }
        }

        await store.send(.preferences(.loadPreferences))
        box.setValue(TestAccountID.bob)
        answer.open()
        await store.finish()

        #expect(store.state.preferences == UserPreferences())
    }

    @Test
    func aFolderSortSavedAfterAnAccountSwitchNeverReachesTheNextAccount() async {
        let box = LockIsolated(TestAccountID.alice)
        let answer = AsyncGate()
        let sort = FolderSort(field: BrowseFeature.SortOption.size.rawValue, isAscending: false)
        let echoed = FolderSort(field: BrowseFeature.SortOption.name.rawValue, isAscending: true)
        let state = withDependencies { $0.cacheScope = scopeSource(box) } operation: {
            BrowseFeature.State(serverURL: Fixture.server, directoryPath: TestFolder.docs, title: TestFolder.docs)
        }
        state.$preferences.withLock { $0 = UserPreferences() }
        let store = TestStore(initialState: state) {
            BrowseFeature()
        } withDependencies: {
            $0.cacheScope = scopeSource(box)
            $0.filesClient.saveFolderSort = { _, _, _ in
                try await answer.wait()
                return echoed
            }
        }

        await store.send(.sortChanged(.size, .descending)) {
            $0.$preferences.withLock { $0.setFolderSort(sort, for: TestFolder.docs) }
        }
        box.setValue(TestAccountID.bob)
        answer.open()
        await store.finish()

        #expect(store.state.preferences.folderSort(for: TestFolder.docs) == sort)
    }

    @Test
    func aFavoritesResponseAfterAnAccountSwitchIsSavedUnderTheAccountThatAsked() async {
        let box = LockIsolated(TestAccountID.alice)
        let jsonStore = JSONCacheStore.inMemory()
        let state = withDependencies { $0.cacheScope = scopeSource(box) } operation: {
            FavoritesFeature.State(serverURL: Fixture.server)
        }
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.jsonCacheStore = jsonStore
            $0.cacheScope = scopeSource(box)
            $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.offline }
        }

        box.setValue(TestAccountID.bob)
        await store.send(.favoritesResponse(.success([favorite()]))) {
            $0.phase = .loaded
            $0.favorites = [favorite()]
        }
        await store.receive(\.search.favoritesChanged) { $0.search.favoritePaths = [favorite().path] }
        await store.receive(\.offlineAvailabilityComputed)

        let key = ListCache.key(FavoritesFeature.cacheNamespace, serverURL: Fixture.server)
        #expect(jsonStore.bound(to: TestAccountID.alice).read(key: key) != nil)
        #expect(jsonStore.bound(to: TestAccountID.bob).read(key: key) == nil)
    }

    @Test
    func aSharesResponseAfterAnAccountSwitchIsSavedUnderTheAccountThatAsked() async {
        let box = LockIsolated(TestAccountID.alice)
        let jsonStore = JSONCacheStore.inMemory()
        let state = withDependencies { $0.cacheScope = scopeSource(box) } operation: {
            SharedFeature.State(serverURL: Fixture.server)
        }
        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.jsonCacheStore = jsonStore
            $0.cacheScope = scopeSource(box)
        }

        box.setValue(TestAccountID.bob)
        await store.send(.sharesResponse(.byMe, .success([]))) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
        }

        let key = ListCache.key(SharedFeature.cacheNamespace(.byMe), serverURL: Fixture.server)
        #expect(jsonStore.bound(to: TestAccountID.alice).read(key: key) != nil)
        #expect(jsonStore.bound(to: TestAccountID.bob).read(key: key) == nil)
    }

    @Test
    func aListingSyncAfterAnAccountSwitchIsWrittenUnderTheAccountThatAsked() {
        let box = LockIsolated(TestAccountID.alice)
        let directoryStore = DirectoryCacheStore.inMemory()
        var state = withDependencies { $0.cacheScope = scopeSource(box) } operation: {
            BrowseFeature.State(serverURL: Fixture.server, directoryPath: TestFolder.docs, title: TestFolder.docs)
        }
        state.access = FileAccess(
            canRead: true,
            canWrite: true,
            canUpload: true,
            canDelete: true,
            canShare: true,
            canDownload: true
        )

        box.setValue(TestAccountID.bob)
        withDependencies {
            $0.directoryCacheStore = directoryStore
            $0.date = .constant(Fixture.timestamp)
        } operation: {
            BrowseFeature().syncListingCache(state)
        }

        #expect(directoryStore.bound(to: TestAccountID.alice)
            .read(serverURL: Fixture.server, path: TestFolder.docs) != nil)
        #expect(directoryStore.bound(to: TestAccountID.bob)
            .read(serverURL: Fixture.server, path: TestFolder.docs) == nil)
    }
}
