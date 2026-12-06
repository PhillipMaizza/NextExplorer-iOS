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
struct FolderSizeSettingsFeatureTests {
    typealias Store = TestStoreOf<FolderSizeSettingsFeature>

    let serverURL = SettingsTestSupport.serverURL
    let fetchedURLs = LockIsolated<[URL]>([])
    let patches = LockIsolated<[SystemSettingsPatch]>([])

    func settings(
        mode: FolderSizeMode = .off,
        paths: [String] = [],
        environment: [String] = []
    ) -> FolderSizeSettings {
        FolderSizeSettings(mode: mode, excluded: ExcludedPaths(paths: paths, environmentPaths: environment))
    }

    func store(
        state: FolderSizeSettingsFeature.State? = nil,
        loaded: FolderSizeSettings? = nil,
        features: (@Sendable () throws -> ServerFeatures)? = nil,
        fetch: (@Sendable () throws -> SystemSettings)? = nil,
        update: @escaping @Sendable (SystemSettingsPatch) throws -> SystemSettings = { _ in SystemSettings() }
    ) -> Store {
        let response: @Sendable () throws -> SystemSettings = fetch ?? { SystemSettings(folderSize: loaded) }
        let flags: @Sendable () throws -> ServerFeatures = features ??
            { ServerFeatures(folderSizeMode: loaded?.mode ?? .off) }
        let fetchedURLs = fetchedURLs
        let patches = patches
        return TestStore(initialState: state ?? FolderSizeSettingsFeature.State(serverURL: serverURL)) {
            FolderSizeSettingsFeature()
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

    func loadedState(
        _ folderSize: FolderSizeSettings,
        lockedBy: String? = nil
    ) -> FolderSizeSettingsFeature.State {
        var state = FolderSizeSettingsFeature.State(serverURL: serverURL)
        state.loaded = folderSize
        state.draftPaths = folderSize.excluded.paths
        state.lockedBy = lockedBy
        state.phase = .loaded
        return state
    }

    // MARK: Loading

    @Test
    func loadingSeedsTheModePathsAndLock() async {
        let loaded = settings(mode: .full, paths: ["docker"], environment: ["tmp"])
        let store = store(
            loaded: loaded,
            features: { ServerFeatures(folderSizeMode: .full, folderSizeLockedBy: "FOLDER_SIZE_MODE") }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.lockedBy = "FOLDER_SIZE_MODE"
            $0.effectiveChoice = .full
            $0.loaded = loaded
            $0.draftPaths = ["docker"]
        }

        #expect(store.state.mode == .full)
        #expect(store.state.environmentPaths == ["tmp"])
        #expect(!store.state.isDirty)
        #expect(fetchedURLs.value == [serverURL])
    }

    @Test
    func beforeTheFirstLoadTheModeIsOff() {
        #expect(FolderSizeSettingsFeature.State(serverURL: serverURL).mode == .off)
    }

    @Test
    func aNonAdminResponseIsUnavailable() async {
        let store = store(loaded: nil)

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.effectiveChoice = FolderSizeMode.off
            $0.isUnavailable = true
        }
    }

    @Test
    func whenTheFlagsCannotBeReadTheModeIsNotLocked() async {
        let loaded = settings(mode: .shallow)
        let store = store(loaded: loaded, features: { throw FilesClientError.offline })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.loaded = loaded
        }

        #expect(store.state.lockedBy == nil)
        #expect(store.state.effectiveChoice == nil)
        #expect(store.state.mode == .shallow)
    }

    @Test
    func anEnvironmentDecidedModeShowsWhatTheServerIsDoingNotTheStoredChoice() async {
        let loaded = settings(mode: .off)
        let store = store(
            loaded: loaded,
            features: { ServerFeatures(folderSizeMode: .full, folderSizeLockedBy: "FOLDER_SIZE_MODE") }
        )

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.lockedBy = "FOLDER_SIZE_MODE"
            $0.effectiveChoice = .full
            $0.loaded = loaded
        }

        #expect(store.state.loaded?.mode == FolderSizeMode.off)
        #expect(store.state.mode == .full)
        #expect(store.state.isChoiceLocked)
    }

    @Test
    func aFirstLoadFailureIsTheFailedPhase() async {
        let store = store(fetch: { throw FilesClientError.timedOut })

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse.failure) { $0.phase = .failed(L10n.Error.timedOut) }
    }

    @Test
    func aReloadFailureKeepsTheFormAndShowsTheMessage() async {
        let store = store(state: loadedState(settings()), fetch: { throw FilesClientError.timedOut })

        await store.send(.onAppear)
        await store.receive(\.loadResponse.failure) { $0.errorMessage = L10n.Error.timedOut }
    }

    @Test
    func reloadingKeepsPathsBeingEdited() async {
        var state = loadedState(settings(paths: ["a"]))
        state.draftPaths = ["a", "typed"]
        let store = store(state: state, loaded: settings(paths: ["a", "server"]))

        await store.send(.onAppear)
        await store.receive(\.loadResponse.success) {
            $0.effectiveChoice = FolderSizeMode.off
            $0.loaded = FolderSizeSettings(mode: .off, excluded: ExcludedPaths(paths: ["a", "server"]))
        }

        #expect(store.state.draftPaths == ["a", "typed"])
    }

    @Test
    func nothingReloadsWhileASaveIsInFlight() async {
        var state = loadedState(settings())
        state.isSaving = true
        let store = store(state: state)

        await store.send(.onAppear)
        await store
            .send(
                .loadResponse(
                    .success(ServerSettingsSnapshot(settings: SystemSettings(folderSize: settings(mode: .full))))
                )
            )

        #expect(fetchedURLs.value.isEmpty)
    }

    // MARK: The mode

    @Test(arguments: [
        (FolderSizeMode.off, FolderSizeMode.shallow),
        (.off, .full),
        (.shallow, .full),
        (.full, .off),
        (.shallow, .off)
    ])
    func changingTheModeSavesAtOnceSendingOnlyTheMode(from: FolderSizeMode, to: FolderSizeMode) async {
        let store = store(state: loadedState(settings(mode: from, paths: ["a"])), update: { _ in
            SystemSettings(folderSize: FolderSizeSettings(mode: to, excluded: ExcludedPaths(paths: ["a"])))
        })

        await store.send(.choiceChanged(to)) { $0.isSaving = true }
        await store.receive(.saveResponse(
            .success(FolderSizeSettings(mode: to, excluded: ExcludedPaths(paths: ["a"]))),
            replacesPaths: false
        )) {
            $0.isSaving = false
            $0.loaded = FolderSizeSettings(mode: to, excluded: ExcludedPaths(paths: ["a"]))
            $0.effectiveChoice = to
        }
        await store.receive(.delegate(.saved))

        #expect(patches.value.map(\.folderSize) == [SystemSettingsPatch.FolderSizePatch(mode: to)])
    }

    @Test
    func aLockedModeDoesNotChangeOrCallTheServer() async {
        let store = store(state: loadedState(settings(mode: .full), lockedBy: "FOLDER_SIZE_MODE"))

        await store.send(.choiceChanged(.off))

        #expect(store.state.mode == .full)
        #expect(patches.value.isEmpty)
    }

    @Test
    func choosingTheModeAlreadyInForceDoesNothing() async {
        let store = store(state: loadedState(settings(mode: .shallow)))

        await store.send(.choiceChanged(.shallow))

        #expect(patches.value.isEmpty)
    }

    @Test
    func aSecondModeChangeWhileSavingIsIgnored() async {
        var state = loadedState(settings(mode: .off))
        state.isSaving = true
        let store = store(state: state)

        await store.send(.choiceChanged(.full))

        #expect(patches.value.isEmpty)
    }

    @Test
    func aFailedModeSaveLeavesTheModeWhereItWasAndShowsTheMessage() async {
        let store = store(state: loadedState(settings(mode: .off)), update: { _ in
            throw FilesClientError.serverMessage(statusCode: 403, message: "Admin access required.")
        })

        await store.send(.choiceChanged(.full)) { $0.isSaving = true }
        await store.receive(.saveResponse(
            .failure(.serverMessage(statusCode: 403, message: "Admin access required.")),
            replacesPaths: false
        )) {
            $0.isSaving = false
            $0.errorMessage = "Admin access required."
        }

        #expect(store.state.mode == .off)
    }

    @Test
    func theModeSavingKeepsUnsavedPathEdits() async {
        var state = loadedState(settings(mode: .off, paths: ["a"]))
        state.draftPaths = ["a", "typed"]
        let echoed = settings(mode: .full, paths: ["a"])
        let store = store(state: state, update: { _ in SystemSettings(folderSize: echoed) })

        await store.send(.choiceChanged(.full)) { $0.isSaving = true }
        await store.receive(.saveResponse(.success(echoed), replacesPaths: false)) {
            $0.isSaving = false
            $0.loaded = echoed
            $0.effectiveChoice = .full
        }
        await store.receive(.delegate(.saved))

        #expect(store.state.draftPaths == ["a", "typed"])
        #expect(store.state.isDirty)
    }

    // MARK: Excluded paths
}
