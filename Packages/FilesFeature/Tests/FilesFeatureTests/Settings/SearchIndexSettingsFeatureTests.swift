import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SearchIndexSettingsFeatureTests {
    private typealias Store = TestStoreOf<SearchIndexSettingsFeature>

    private let serverURL = SettingsTestSupport.serverURL
    private let fetchedURLs = LockIsolated<[URL]>([])
    private let patches = LockIsolated<[SystemSettingsPatch]>([])

    private func settings(
        enabled: Bool = false,
        paths: [String] = [],
        environment: [String] = []
    ) -> SearchIndexSettings {
        SearchIndexSettings(isEnabled: enabled, excluded: ExcludedPaths(paths: paths, environmentPaths: environment))
    }

    private func store(
        state: SearchIndexSettingsFeature.State? = nil,
        loaded: SearchIndexSettings? = nil,
        features: (@Sendable () throws -> ServerFeatures)? = nil,
        fetch: (@Sendable () throws -> SystemSettings)? = nil,
        update: @escaping @Sendable (SystemSettingsPatch) throws -> SystemSettings = { _ in SystemSettings() }
    ) -> Store {
        let response: @Sendable () throws -> SystemSettings = fetch ?? { SystemSettings(searchIndex: loaded) }
        let flags: @Sendable () throws -> ServerFeatures = features ??
            { ServerFeatures(isSearchIndexEnabled: loaded?.isEnabled ?? false) }
        let fetchedURLs = fetchedURLs
        let patches = patches
        return TestStore(initialState: state ?? SearchIndexSettingsFeature.State(serverURL: serverURL)) {
            SearchIndexSettingsFeature()
        } withDependencies: {
            $0.filesClient.fetchSystemSettings = { url in
                fetchedURLs.withValue { $0.append(url) }
                return try response()
            }
            $0.filesClient.serverFeatures = { _ in try flags() }
            $0.filesClient.updateSystemSettings = { _, patch in
                patches.withValue { $0.append(patch) }
                return try update(patch)
            }
        }
    }

    private func loadedState(
        _ searchIndex: SearchIndexSettings,
        lockedBy: String? = nil
    ) -> SearchIndexSettingsFeature.State {
        var state = SearchIndexSettingsFeature.State(serverURL: serverURL)
        state.loaded = searchIndex
        state.draftPaths = searchIndex.excluded.paths
        state.lockedBy = lockedBy
        state.phase = .loaded
        return state
    }

    // MARK: Loading

    @Test
    func loadingSeedsThePathsAndTheLock() async {
        let loaded = settings(enabled: true, paths: ["Backups"], environment: ["tmp"])
        let store = store(
            loaded: loaded,
            features: { ServerFeatures(isSearchIndexEnabled: true, searchIndexLockedBy: "SEARCH_INDEX") }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.lockedBy = "SEARCH_INDEX"
            $0.effectiveChoice = true
            $0.loaded = loaded
            $0.draftPaths = ["Backups"]
        }

        #expect(store.state.environmentPaths == ["tmp"])
        #expect(store.state.isEnabled)
        #expect(!store.state.isDirty)
        #expect(fetchedURLs.value == [serverURL])
    }

    @Test
    func whenTheFlagsCannotBeReadTheSwitchIsNotLocked() async {
        let loaded = settings(enabled: true)
        let store = store(loaded: loaded, features: { throw FilesClientError.offline })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.loaded = loaded
        }

        #expect(store.state.lockedBy == nil)
        #expect(store.state.effectiveChoice == nil)
        #expect(store.state.isEnabled)
    }

    @Test
    func aNonAdminResponseIsUnavailable() async {
        let store = store(loaded: nil)

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.effectiveChoice = false
            $0.isUnavailable = true
        }
    }

    @Test
    func anEnvironmentDecidedSwitchShowsWhatTheServerIsDoingNotTheStoredChoice() async {
        let loaded = settings(enabled: false)
        let store = store(
            loaded: loaded,
            features: { ServerFeatures(isSearchIndexEnabled: true, searchIndexLockedBy: "SEARCH_INDEX") }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.lockedBy = "SEARCH_INDEX"
            $0.effectiveChoice = true
            $0.loaded = loaded
        }

        #expect(!(store.state.loaded?.isEnabled ?? true))
        #expect(store.state.isEnabled)
        #expect(store.state.isChoiceLocked)
    }

    // MARK: The switch

    @Test(arguments: [true, false])
    func movingTheSwitchSavesAtOnceSendingOnlyTheSwitch(to enabled: Bool) async {
        let echoed = settings(enabled: enabled, paths: ["a"])
        let store = store(
            state: loadedState(settings(enabled: !enabled, paths: ["a"])),
            update: { _ in SystemSettings(searchIndex: echoed) }
        )

        await store.send(.choiceChanged(enabled)) { $0.isSaving = true }
        await store.receive(.saveResponse(.success(echoed), replacesPaths: false)) {
            $0.isSaving = false
            $0.loaded = echoed
            $0.effectiveChoice = enabled
        }
        await store.receive(.delegate(.saved))

        #expect(patches.value.map(\.searchIndex) == [SystemSettingsPatch.SearchIndexPatch(isEnabled: enabled)])
    }

    // MARK: Excluded paths

    @Test
    func displayedPathsMergeServerAndDraftSorted() {
        var state = loadedState(settings(paths: ["Zeta", Constants.alphaPath]))
        state.draftPaths = [Constants.alphaPath, "Mid"]

        #expect(state.displayedPaths == [Constants.alphaPath, "Mid", "Zeta"])
    }

    @Test
    func savingThePathsSendsOnlyThePathsAndAdoptsTheServersList() async {
        let echoed = settings(enabled: true, paths: ["normalised"])
        let store = store(
            state: loadedState(settings(enabled: true)),
            update: { _ in SystemSettings(searchIndex: echoed) }
        )

        await store.send(.newPathChanged("raw")) { $0.newPath = "raw" }
        await store.send(.addPathTapped) {
            $0.draftPaths = ["raw"]
            $0.newPath = ""
        }
        await store.send(.saveTapped) { $0.isSaving = true }
        await store.receive(.saveResponse(.success(echoed), replacesPaths: true)) {
            $0.isSaving = false
            $0.loaded = echoed
            $0.draftPaths = ["normalised"]
        }
        await store.receive(.delegate(.saved))

        #expect(patches.value.map(\.searchIndex) == [SystemSettingsPatch.SearchIndexPatch(excludedPaths: ["raw"])])
        #expect(!store.state.isDirty)
    }

    @Test
    func anEchoWithoutTheSearchIndexIsAFailedSave() async {
        let store = store(state: loadedState(settings()), update: { _ in SystemSettings() })

        await store.send(.choiceChanged(true)) { $0.isSaving = true }
        await store.receive(.saveResponse(
            .failure(.decoding("Settings response carried no search index.")),
            replacesPaths: false
        )) {
            $0.isSaving = false
            $0.errorMessage = L10n.Error.decoding
        }
    }
}

private enum Constants {
    static let alphaPath = "alpha"
}
