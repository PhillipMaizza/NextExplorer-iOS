@testable import AppFeature
import ComposableArchitecture
import CoreModels
import FilesFeature
import FilesSettings
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("AppFeature menu state", .isolatedDependencies)
    struct AppMenuStateTests: AppRoutingSuite {
        let recorder = WipeRecorder()

        @Test("Signed out, the Go menu has no recent folders and Show Hidden Files is off")
        func signedOutMenuIsEmpty() {
            let state = AppFeature.State()
            #expect(state.recentFolders.isEmpty)
            #expect(!state.showsHiddenFiles)
        }

        @Test("Signed in, the menu reads the session's recent folders and hidden files preference")
        func signedInMenuReadsTheSession() {
            var state = authenticated(AppFixtures.serverA, AppFixtures.userA)
            state.destination.modify(\.authenticated) {
                $0.mainTab.recentFolders = [TestPath.filesDocuments, TestPath.docsLowercase]
            }
            #expect(state.recentFolders == [TestPath.filesDocuments, TestPath.docsLowercase])

            guard case let .authenticated(session) = state.destination else {
                Issue.record("expected a session")
                return
            }
            let shown = UserPreferences(shouldShowHiddenFiles: true, shouldShowThumbnails: true)
            session.mainTab.settings.$preferences.withLock { $0 = shown }
            #expect(state.showsHiddenFiles)
            session.mainTab.settings.$preferences.withLock { $0 = UserPreferences() }
            #expect(!state.showsHiddenFiles)
        }
    }
}
