import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FolderPickerFeature
import Foundation
import Localization
import ShareUploads
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct LaunchFolderSettingsTests {
    private enum Constants {
        static let launch = "Media/Photos"
    }

    private let user = User(id: "1", username: TestUser.jane, email: nil, roles: [])

    @Test("Clear in Settings sends the account back to the top at launch")
    func clearForgetsTheFolder() async {
        let accountID = SessionCredentials.accountID(serverURL: SettingsTestSupport.serverURL, username: TestUser.jane)
        let launchFolders = LaunchFolderClient.inMemory([accountID: Constants.launch])
        let state = SettingsFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        state.$launchFolder.withLock { $0 = Constants.launch }
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }

        await store.send(.launchFolderClearTapped) {
            $0.$launchFolder.withLock { $0 = nil }
        }
        #expect(launchFolders.load(accountID) == nil)
    }

    @Test("Tapping the folder opens the picker one level up, and the folder picked opens at launch")
    func chooseFromSettings() async {
        let accountID = SessionCredentials.accountID(serverURL: SettingsTestSupport.serverURL, username: TestUser.jane)
        let launchFolders = LaunchFolderClient.inMemory()
        let state = SettingsFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        state.$launchFolder.withLock { $0 = Constants.launch }
        let store = TestStore(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }

        await store.send(.launchFolderChooseTapped) {
            $0.launchFolderPicker = DestinationPickerFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                launchFolderStartingAt: TestFolder.media
            )
        }
        await store.send(.launchFolderPicker(.presented(.delegate(.confirmed(destination: TestFolder.docs))))) {
            $0.launchFolderPicker = nil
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
            launchFolder: Constants.launch
        )
        #expect(first.launchFolder == Constants.launch)
        let second = MainTabFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        #expect(second.launchFolder == nil)
    }

    @Test("A gone launch folder is forgotten with one notice")
    func goneFolderIsForgottenOnce() async {
        let launchFolders = LaunchFolderClient.inMemory(["": Constants.launch])
        let store = TestStore(
            initialState: MainTabFeature.State(
                serverURL: SettingsTestSupport.serverURL,
                user: user,
                launchFolder: Constants.launch
            )
        ) {
            MainTabFeature()
        } withDependencies: {
            $0.launchFolders = launchFolders
        }

        await store.send(.browse(.delegate(.launchFolderMissing))) {
            $0.$launchFolder.withLock { $0 = nil }
            $0.launchFolderNotice = L10n.Browse.launchFolderMissing(TestFolder.photos)
        }
        await store.send(.browse(.delegate(.launchFolderMissing)))
        #expect(launchFolders.load("") == nil)
    }
}
