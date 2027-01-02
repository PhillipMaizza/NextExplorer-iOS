import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSettingsTestSupport
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AccountChangeTests: SettingsFeatureTestSupport {
    typealias Change = SettingsFeature.State.AccountChange

    struct ReadingCase: Sendable {
        let change: Change
        let isSigningOut: Bool
        let isConfirmingSignOut: Bool
        let error: String?
    }

    @Test("Each account change state reads as one screen state", arguments: [
        ReadingCase(change: .idle, isSigningOut: false, isConfirmingSignOut: false, error: nil),
        ReadingCase(change: .confirmingSignOut, isSigningOut: false, isConfirmingSignOut: true, error: nil),
        ReadingCase(change: .signingOut, isSigningOut: true, isConfirmingSignOut: true, error: nil),
        ReadingCase(change: .leaving, isSigningOut: true, isConfirmingSignOut: false, error: nil),
        ReadingCase(
            change: .failed,
            isSigningOut: false,
            isConfirmingSignOut: false,
            error: L10n.Settings.accountChangeFailed
        ),
        ReadingCase(
            change: .signOutFailed,
            isSigningOut: false,
            isConfirmingSignOut: true,
            error: L10n.Settings.signOutFailed
        ),
    ])
    func readings(_ testCase: ReadingCase) {
        var state = makeState()
        state.account.accountChange = testCase.change

        #expect(state.account.isSigningOut == testCase.isSigningOut)
        #expect(state.account.isConfirmingSignOut == testCase.isConfirmingSignOut)
        #expect(state.account.accountChangeError == testCase.error)
    }

    @Test("A confirmed sign out is handed from the account to the app")
    func confirmButtonTapped() async {
        var state = makeState()
        state.account.accountChange = .confirmingSignOut
        let store = makeStore(state: state)

        await store.send(.account(.confirmSignOutButtonTapped))
        await store.receive(\.account.delegate, .signOut)
        await store.receive(\.delegate, .signOutButtonTapped)
    }
}
