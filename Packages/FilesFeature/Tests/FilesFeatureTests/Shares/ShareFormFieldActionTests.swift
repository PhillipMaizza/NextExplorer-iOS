import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ShareFormFieldActionTests {
    private func createStore(
        configure: (inout CreateShareLinkFeature.State) -> Void = { _ in }
    ) -> TestStoreOf<CreateShareLinkFeature> {
        var state = CreateShareLinkFeature.State(
            serverURL: TestHost.serverURL,
            itemName: FilesFeatureTestValue.reportName,
            itemPath: SampleName.documents,
            isDirectory: false,
            now: MockDate.date
        )
        configure(&state)
        return TestStore(initialState: state) { CreateShareLinkFeature() }
    }

    private func editStore(
        hasPassword: Bool,
        configure: (inout EditShareFeature.State) -> Void = { _ in }
    ) -> TestStoreOf<EditShareFeature> {
        var state = EditShareFeature.State(
            serverURL: TestHost.serverURL,
            share: .editFixture(hasPassword: hasPassword),
            now: MockDate.date
        )
        configure(&state)
        return TestStore(initialState: state) { EditShareFeature() }
    }

    @Test("Typing a label on a new link stores it as typed")
    func createLabelIsStored() async {
        let store = createStore()

        await store.send(.labelChanged(TestFolder.bills)) { $0.label = TestFolder.bills }
    }

    @Test("Choosing how a direct link opens stores the mode", arguments: [DirectLinkMode.inline, .raw, .download])
    func createDirectLinkModeIsStored(mode: DirectLinkMode) async {
        let store = createStore()

        await store.send(.directLinkModeChanged(mode)) { $0.directLinkMode = mode }
    }

    @Test("Switching the password on or off clears a shown error but keeps the typed password")
    func createPasswordSwitchClearsTheError() async {
        let store = createStore {
            $0.password = TestAccount.password
            $0.errorMessage = L10n.CreateShare.errorPasswordRequired
        }

        await store.send(.passwordEnabledChanged(true)) {
            $0.isPasswordEnabled = true
            $0.errorMessage = nil
        }
        await store.send(.passwordEnabledChanged(false)) { $0.isPasswordEnabled = false }
    }

    @Test("Typing a label on an edited link stores it as typed")
    func editLabelIsStored() async {
        let store = editStore(hasPassword: false)

        await store.send(.labelChanged(TestFolder.bills)) { $0.label = TestFolder.bills }
    }

    @Test("Switching the password off drops the new password and the missing password error")
    func editPasswordOffClearsThePasswordAndItsError() async {
        let store = editStore(hasPassword: false) {
            $0.isPasswordEnabled = true
            $0.newPassword = TestAccount.password
            $0.fieldError = .passwordRequired
        }

        await store.send(.wantsPasswordChanged(false)) {
            $0.isPasswordEnabled = false
            $0.newPassword = ""
            $0.fieldError = nil
        }
    }
}
