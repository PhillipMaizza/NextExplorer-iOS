import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSettingsTestSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsPromptTests: SettingsFeatureTestSupport {
    @Test
    func tappingLicensesAndDismissingItClosesTheSheet() async {
        let store = makeStore(state: makeState(user: admin))

        await store.send(.licensesButtonTapped) { $0.prompt = .licenses }
        await store.send(.promptDismissed(.licenses)) { $0.prompt = nil }
    }

    @Test
    func theRenameExtensionInfoOpensFromItsIconAndClosesOnDismiss() async {
        let store = makeStore(state: makeState(user: admin))

        await store.send(.renameExtensionInfoButtonTapped) { $0.prompt = .renameExtensionInfo }
        await store.send(.promptDismissed(.renameExtensionInfo)) { $0.prompt = nil }
    }

    @Test
    func theDiscardPromptIsRequestedAndDismissed() async {
        let store = makeStore(state: makeState(user: admin))

        await store.send(.discardPromptRequested) { $0.prompt = .discardChanges }
        await store.send(.promptDismissed(.discardChanges)) { $0.prompt = nil }
    }

    @Test
    func dismissingAPromptAnotherOneReplacedLeavesTheReplacement() async {
        var state = makeState(user: admin)
        state.prompt = .discardChanges
        let store = makeStore(state: state)

        await store.send(.promptDismissed(.licenses))
        await store.send(.licensesButtonTapped) { $0.prompt = .licenses }
        await store.send(.promptDismissed(.discardChanges))
    }
}
