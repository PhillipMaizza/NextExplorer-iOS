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

extension ShareFormFieldActionTests {
    @Test("Choosing an expiry date on a new link keeps it, marks the expiry as touched and clears an error")
    func createExpiryDateIsKeptAndTouched() async {
        let date = MockDate.date.addingTimeInterval(86_400 * 3)
        let store = createStore { $0.errorMessage = L10n.CreateShare.errorPastExpiration }

        await store.send(.expiresAtChanged(date)) {
            $0.expiresAt = date
            $0.hasTouchedExpiry = true
            $0.errorMessage = nil
        }
    }

    @Test("Choosing who can do what on an edited link applies the choice to the permissions and clears an error")
    func editAccessChoiceAppliesToThePermissions() async {
        let store = editStore(hasPassword: false) { $0.errorMessage = L10n.CreateShare.errorPastExpiration }
        let before = store.state.permissions
        let from = store.state.accessChoice

        await store.send(.accessChoiceChanged(.viewOnly)) {
            $0.permissions = ShareAccessChoice.viewOnly.applied(to: before, from: from)
            $0.accessChoice = .viewOnly
            $0.errorMessage = nil
        }
        #expect(!store.state.permissions.canDownload)
    }

    @Test("Ticking a person on an edited link adds them, ticking again removes them")
    func editUsersAreToggled() async {
        let store = editStore(hasPassword: false)

        await store.send(.userToggled("u2")) { $0.selectedUserIDs = ["u2"] }
        await store.send(.userToggled("u3")) { $0.selectedUserIDs = ["u2", "u3"] }
        await store.send(.userToggled("u2")) { $0.selectedUserIDs = ["u3"] }
    }
}
