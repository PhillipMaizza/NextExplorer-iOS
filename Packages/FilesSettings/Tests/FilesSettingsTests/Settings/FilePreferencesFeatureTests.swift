import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSupportTestSupport
import FolderPickerFeature
import Foundation
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FilePreferencesFeatureTests {
    private let accountID = TestID.name()

    private func makeState(launchFolder: String? = nil) -> FilePreferencesFeature.State {
        let state = FilePreferencesFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            accountID: accountID,
            preferencesPhase: .loading
        )
        state.$preferences.withLock { $0 = UserPreferences() }
        state.$launchFolder.withLock { $0 = launchFolder }
        return state
    }

    private func makeStore(
        state: FilePreferencesFeature.State? = nil,
        configure: @escaping (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<FilePreferencesFeature> {
        TestStore(initialState: state ?? makeState()) {
            FilePreferencesFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test
    func reloadingAdoptsTheServersPreferences() async {
        let store = makeStore {
            $0.filesClient.fetchPreferences = { _ in UserPreferences(shouldShowHiddenFiles: true) }
        }

        await store.send(.loadPreferences)
        await store.receive(\.preferencesResponse.success) {
            $0.preferencesPhase = .loaded
            $0.$preferences.withLock { $0 = UserPreferences(shouldShowHiddenFiles: true) }
        }
    }

    @Test
    func theScreenAppearingStartsTheLoadAndShowsItAsLoading() async {
        var state = makeState()
        state.preferencesPhase = .idle
        let store = makeStore(state: state) {
            $0.filesClient.fetchPreferences = { _ in throw FilesClientError.offline }
        }

        await store.send(.loadRequested) { $0.preferencesPhase = .loading }
        await store.receive(\.loadPreferences)
        await store.receive(\.preferencesResponse.failure) {
            $0.preferencesPhase = .failed(FilesClientError.offline.userMessage)
        }
    }

    @Test("An answer or a failure from another account scope is dropped", arguments: [
        Result<UserPreferences, FilesClientError>.success(UserPreferences(shouldShowHiddenFiles: true)),
        .failure(.offline),
        .failure(.server(statusCode: 500)),
    ])
    func aResultFromAnotherAccountScopeIsDropped(answer: Result<UserPreferences, FilesClientError>) async {
        let scope = LockIsolated(TestValue.first)
        let store = makeStore {
            $0.cacheScope.current = { scope.value }
            $0.filesClient.fetchPreferences = { _ in
                scope.setValue(TestValue.second)
                return try answer.get()
            }
        }

        await store.send(.loadPreferences)
        await store.finish()
    }

    @Test
    func aSecondReloadReplacesTheOneStillInFlight() async {
        let hold = AsyncGate()
        let calls = LockIsolated(0)
        let store = makeStore {
            $0.filesClient.fetchPreferences = { _ in
                let call = calls.withValue { value -> Int in
                    value += 1
                    return value
                }
                if call == 1 {
                    try await hold.wait()
                }
                return UserPreferences(shouldShowThumbnails: false)
            }
        }

        await store.send(.loadPreferences)
        await store.send(.loadPreferences)
        await store.receive(\.preferencesResponse.success) {
            $0.preferencesPhase = .loaded
            $0.$preferences.withLock { $0 = UserPreferences(shouldShowHiddenFiles: false, shouldShowThumbnails: false) }
        }
    }

    @Test(arguments: [
        (FilePreferencesFeature.Action.showHiddenFilesToggled(true), UserPreferenceKey.showHiddenFiles, true),
        (.setShowThumbnails(false), .showThumbnails, false),
    ])
    func aToggleUpdatesTheSharedPreferencesAndPersistsOptimistically(
        action: FilePreferencesFeature.Action,
        key: UserPreferenceKey,
        value: Bool
    ) async {
        let recorded = LockIsolated<[String]>([])
        let store = makeStore {
            $0.filesClient.updatePreference = { _, key, value in
                recorded.withValue { $0.append("\(key.rawValue)=\(value)") }
            }
        }

        await store.send(action) { state in
            state.$preferences.withLock { $0[key] = value }
        }
        await store.finish()

        #expect(recorded.value == ["\(key.rawValue)=\(value)"])
    }

    @Test("A switch the server did not save goes back to the last saved value", arguments: [
        [true],
        [true, false, true],
        [true, false],
    ])
    func aFailedSaveGoesBack(taps: [Bool]) async {
        let gate = AsyncGate()
        let store = makeStore {
            $0.filesClient.updatePreference = { _, _, _ in
                try await gate.wait()
                throw FilesClientError.offline
            }
        }

        var lastSave: TestStoreTask?
        for value in taps {
            lastSave = await store.send(.showHiddenFilesToggled(value)) {
                $0.$preferences.withLock { $0.shouldShowHiddenFiles = value }
            }
        }
        gate.open()
        await lastSave?.finish()
        store.assert { $0.$preferences.withLock { $0.shouldShowHiddenFiles = false } }
    }

    @Test("A save cut short never outlives what the server says next")
    func aFailedSaveGoesBackToTheLoadedValue() async {
        let gate = AsyncGate()
        let store = makeStore {
            $0.filesClient.fetchPreferences = { _ in UserPreferences(shouldShowHiddenFiles: true) }
            $0.filesClient.updatePreference = { _, _, _ in
                try await gate.wait()
                throw FilesClientError.offline
            }
        }

        let cutShort = await store.send(.showHiddenFilesToggled(true)) {
            $0.$preferences.withLock { $0.shouldShowHiddenFiles = true }
        }
        await cutShort.cancel()
        await store.send(.loadPreferences)
        await store.receive(\.preferencesResponse.success) { $0.preferencesPhase = .loaded }

        let save = await store.send(.showHiddenFilesToggled(false)) {
            $0.$preferences.withLock { $0.shouldShowHiddenFiles = false }
        }
        gate.open()
        await save.finish()
        store.assert { $0.$preferences.withLock { $0.shouldShowHiddenFiles = true } }
    }

    @Test("A save that fails after switching accounts leaves the new account's switch alone")
    func aLateFailureStaysWithItsAccount() async {
        let gate = AsyncGate()
        let scope = LockIsolated(TestAccountID.alice)
        let store = makeStore {
            $0.cacheScope.current = { scope.value }
            $0.filesClient.updatePreference = { _, _, _ in
                try await gate.wait()
                throw FilesClientError.offline
            }
        }

        await store.send(.showHiddenFilesToggled(true)) {
            $0.$preferences.withLock { $0.shouldShowHiddenFiles = true }
        }
        scope.setValue(TestAccountID.bob)
        gate.open()
        await store.finish()
        #expect(store.state.preferences.shouldShowHiddenFiles)
    }

    @Test
    func clearingForgetsTheLaunchFolderForTheAccount() async {
        let launchFolders = LaunchFolderClient.inMemory([accountID: TestPath.mediaPhotos])
        let store = makeStore(state: makeState(launchFolder: TestPath.mediaPhotos)) {
            $0.launchFolders = launchFolders
        }

        await store.send(.launchFolderClearButtonTapped) {
            $0.$launchFolder.withLock { $0 = nil }
        }
        await store.finish()

        #expect(launchFolders.load(accountID) == nil)
    }

    @Test("Choosing opens the picker one level above the current folder, or at the top", arguments: [
        (TestPath.mediaPhotos as String?, SampleName.media),
        (TestPath.mediaPhotos2024, TestPath.mediaPhotos),
        (SampleName.media, TestPath.root),
        ("Médias/Été 2024", "Médias"),
        (nil, TestPath.root),
    ])
    func choosingOpensThePickerAboveTheLaunchFolder(launchFolder: String?, startPath: String) async {
        let store = makeStore(state: makeState(launchFolder: launchFolder))

        await store.send(.launchFolderChooseButtonTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: startPath
            )
        }
    }

    @Test
    func theFolderPickedOpensAtLaunchAndClosesThePicker() async {
        let launchFolders = LaunchFolderClient.inMemory()
        let store = makeStore(state: makeState(launchFolder: TestPath.mediaPhotos)) {
            $0.launchFolders = launchFolders
        }
        await store.send(.launchFolderChooseButtonTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: SampleName.media
            )
        }

        await store.send(.launchFolderPicker(.presented(.delegate(.confirmed(destination: TestFolder.docs))))) {
            $0.launchFolderPicker = nil
            $0.$launchFolder.withLock { $0 = TestFolder.docs }
        }
        await store.finish()

        #expect(launchFolders.load(accountID) == TestFolder.docs)
    }

    @Test
    func cancellingThePickerKeepsTheFolder() async {
        let store = makeStore(state: makeState(launchFolder: TestPath.mediaPhotos))
        await store.send(.launchFolderChooseButtonTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: SampleName.media
            )
        }

        await store.send(.launchFolderPicker(.presented(.delegate(.cancelled)))) {
            $0.launchFolderPicker = nil
        }
    }

    @Test
    func aFailedReloadKeepsThePreferencesAlreadyAdopted() async {
        let adopted = UserPreferences(shouldShowHiddenFiles: true, shouldShowThumbnails: false)
        let state = makeState()
        state.$preferences.withLock { $0 = adopted }
        let store = makeStore(state: state) {
            $0.filesClient.fetchPreferences = { _ in throw FilesClientError.offline }
        }

        await store.send(.loadPreferences)
        await store.receive(\.preferencesResponse.failure) {
            $0.preferencesPhase = .failed(FilesClientError.offline.userMessage)
        }

        #expect(store.state.preferences == adopted)
    }
}
