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

    @Test
    func aFailedReloadSaysWhy() async {
        let store = makeStore {
            $0.filesClient.fetchPreferences = { _ in throw FilesClientError.offline }
        }

        await store.send(.loadPreferences)
        await store.receive(\.preferencesResponse.failure) {
            $0.preferencesPhase = .failed(FilesClientError.offline.userMessage)
        }
    }

    @Test
    func anAnswerFromAnotherAccountScopeIsDropped() async {
        let scope = LockIsolated("first")
        let store = makeStore {
            $0.cacheScope.current = { scope.value }
            $0.filesClient.fetchPreferences = { _ in
                scope.setValue("second")
                return UserPreferences(shouldShowHiddenFiles: true)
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

    @Test
    func aFailedPersistLeavesTheOptimisticToggleInPlace() async {
        let store = makeStore {
            $0.filesClient.updatePreference = { _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.showHiddenFilesToggled(true)) {
            $0.$preferences.withLock { $0.shouldShowHiddenFiles = true }
        }
        await store.finish()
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

    @Test
    func choosingOpensThePickerOneLevelAboveTheCurrentFolder() async {
        let store = makeStore(state: makeState(launchFolder: TestPath.mediaPhotos))

        await store.send(.launchFolderChooseButtonTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: SampleName.media
            )
        }
    }

    @Test
    func choosingWithNoFolderYetStartsAtTheTop() async {
        let store = makeStore()

        await store.send(.launchFolderChooseButtonTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: ""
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
    func dismissingThePickerBySwipeClosesItWithoutSaving() async {
        let store = makeStore()
        await store.send(.launchFolderChooseButtonTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: ""
            )
        }

        await store.send(.launchFolderPicker(.dismiss)) {
            $0.launchFolderPicker = nil
        }
    }

    @Test
    func aFailureForAnotherAccountScopeIsDropped() async {
        let scope = LockIsolated("first")
        let store = makeStore {
            $0.cacheScope.current = { scope.value }
            $0.filesClient.fetchPreferences = { _ in
                scope.setValue("second")
                throw FilesClientError.offline
            }
        }

        await store.send(.loadPreferences)
        await store.finish()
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

    @Test
    func theLaunchFolderPickerOpensAtTheTopForAFolderAtTheTopLevel() async {
        let store = makeStore(state: makeState(launchFolder: SampleName.media))

        await store.send(.launchFolderChooseButtonTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: ""
            )
        }
    }
}
