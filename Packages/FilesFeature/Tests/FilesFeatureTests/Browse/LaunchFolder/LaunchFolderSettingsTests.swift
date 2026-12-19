import ComposableArchitecture
import CoreModels
@testable import FilesFeature
@testable import FilesSettings
import FilesSupportTestSupport
import FolderPickerFeature
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct LaunchFolderSettingsTests {
    private let user = User(id: "1", username: TestUser.jane, email: nil, roles: [])

    @Test("Clear in Settings sends the account back to the top at launch")
    func clearForgetsTheFolder() async {
        let accountID = SessionCredentials.accountID(serverURL: SettingsTestSupport.serverURL, username: TestUser.jane)
        let launchFolders = LaunchFolderClient.inMemory([accountID: TestPath.mediaPhotos])
        let state = SettingsFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        state.$launchFolder.withLock { $0 = TestPath.mediaPhotos }
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }

        await store.send(.preferences(.launchFolderClearButtonTapped)) {
            $0.$launchFolder.withLock { $0 = nil }
        }
        #expect(launchFolders.load(accountID) == nil)
    }

    @Test("Tapping the folder opens the picker one level up, and the folder picked opens at launch")
    func chooseFromSettings() async {
        let accountID = SessionCredentials.accountID(serverURL: SettingsTestSupport.serverURL, username: TestUser.jane)
        let launchFolders = LaunchFolderClient.inMemory()
        let state = SettingsFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        state.$launchFolder.withLock { $0 = TestPath.mediaPhotos }
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }

        await store.send(.preferences(.launchFolderChooseButtonTapped)) {
            $0.filePreferences.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: SampleName.media
            )
        }
        await store
            .send(.preferences(.launchFolderPicker(.presented(.delegate(.confirmed(destination: TestFolder.docs)))))) {
                $0.filePreferences.launchFolderPicker = nil
                $0.$launchFolder.withLock { $0 = TestFolder.docs }
            }
        #expect(launchFolders.load(accountID) == TestFolder.docs)
    }

    @Test("Settings keys the folder by the same account the app mounts with")
    func settingsAccountMatchesTheSession() {
        let state = SettingsFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        #expect(state.uploadDefaults.accountID == SessionCredentials.accountID(
            serverURL: SettingsTestSupport.serverURL,
            username: TestUser.jane
        ))
    }

    @Test("A new session shows its own launch folder, never the last account's")
    func mountResetsTheSharedFolder() {
        let first = MainTabFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            user: user,
            launchFolder: TestPath.mediaPhotos
        )
        #expect(first.launchFolder == TestPath.mediaPhotos)
        let second = MainTabFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        #expect(second.launchFolder == nil)
    }

    @Test("A gone launch folder is forgotten with one notice")
    func goneFolderIsForgottenOnce() async {
        let accountID = SessionCredentials.accountID(serverURL: SettingsTestSupport.serverURL, username: TestUser.jane)
        let launchFolders = LaunchFolderClient.inMemory([accountID: TestPath.mediaPhotos])
        let state = withDependencies { $0.cacheScope.current = { accountID } } operation: {
            MainTabFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                user: user,
                launchFolder: TestPath.mediaPhotos
            )
        }
        let store = TestStore(initialState: state) {
            MainTabFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }

        await store.send(.browse(.delegate(.launchFolderMissing))) {
            $0.$launchFolder.withLock { $0 = nil }
        }
        await store.receive(\.launchFolderChoice.missingReported) {
            $0.launchFolderChoice.notice = .missing(TestPath.mediaPhotos)
        }
        await store.send(.browse(.delegate(.launchFolderMissing)))
        await store.receive(\.launchFolderChoice.missingReported)
        #expect(launchFolders.load(accountID) == nil)
    }
}
