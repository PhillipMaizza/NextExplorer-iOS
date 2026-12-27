import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSettingsTestSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsChildForwardingTests: SettingsFeatureTestSupport {
    private let item = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)

    private func store() -> TestStoreOf<SettingsFeature> {
        TestStore(initialState: makeState()) { SettingsFeature() }
    }

    @Test("The account panel's switch, remove and add requests reach the app")
    func accountRequestsGoUp() async {
        let store = store()

        await store.send(.account(.delegate(.switchAccount(TestAccountID.alice))))
        await store.receive(\.delegate, .switchAccount(TestAccountID.alice))
        await store.send(.account(.delegate(.removeAccount(TestAccountID.alice))))
        await store.receive(\.delegate, .removeAccount(TestAccountID.alice))
        await store.send(.account(.delegate(.addAccountRequested(on: serverURL))))
        await store.receive(\.delegate, .addAccountRequested(on: serverURL))
    }

    @Test("The offline panel's download, cancel, resync, remove and roots requests reach the app")
    func offlineRequestsGoUp() async {
        let store = store()

        await store.send(.offline(.delegate(.startOfflineDownload([item]))))
        await store.receive(\.delegate, .offline(.startOfflineDownload([item])))
        await store.send(.offline(.delegate(.cancelOfflineDownload)))
        await store.receive(\.delegate, .offline(.cancelOfflineDownload))
        await store.send(.offline(.delegate(.resyncOffline)))
        await store.receive(\.delegate, .offline(.resyncOffline))
        await store.send(.offline(.delegate(.removeOfflineFiles)))
        await store.receive(\.delegate, .offline(.removeOfflineFiles))
        await store.send(.offline(.delegate(.offlineRootsRemoved)))
        await store.receive(\.delegate, .offline(.offlineRootsRemoved))
    }
}
