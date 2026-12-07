import ComposableArchitecture
@testable import FilesFeature
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabSaveFailedTests: MainTabTestSupport {
    @Test("A save the keychain refused shows the notice until its toast is dismissed")
    func noticeComesAndGoes() async {
        let store = makeStore()

        await store.send(.saveFailed) { $0.saveFailedNotice = L10n.Common.saveFailed }
        await store.send(.saveFailedNoticeDismissed) { $0.saveFailedNotice = nil }
    }
}
