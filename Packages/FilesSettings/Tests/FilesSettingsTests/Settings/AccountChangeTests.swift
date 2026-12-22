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

    @Test("Sign Out asks only from rest or after a failure, never over a sign out already running", arguments: [
        (Change.idle, Change.confirmingSignOut),
        (.failed, .confirmingSignOut),
        (.confirmingSignOut, .confirmingSignOut),
        (.signingOut, .signingOut),
        (.leaving, .leaving),
        (.signOutFailed, .signOutFailed),
    ])
    func signOutTapped(from: Change, expected: Change) async {
        var state = makeState()
        state.account.accountChange = from
        let store = makeStore(state: state)

        if from == expected {
            await store.send(.account(.signOutButtonTapped))
        } else {
            await store.send(.account(.signOutButtonTapped)) { $0.account.accountChange = expected }
        }
    }

    @Test("Cancel withdraws only the question and keeps a failure, never a running sign out", arguments: [
        (Change.idle, Change.idle),
        (.confirmingSignOut, .idle),
        (.signingOut, .signingOut),
        (.leaving, .leaving),
        (.failed, .failed),
        (.signOutFailed, .failed),
    ])
    func cancelButtonTapped(from: Change, expected: Change) async {
        var state = makeState()
        state.account.accountChange = from
        let store = makeStore(state: state)

        if from == expected {
            await store.send(.account(.cancelSignOutButtonTapped))
        } else {
            await store.send(.account(.cancelSignOutButtonTapped)) { $0.account.accountChange = expected }
        }
    }

    @Test("Confirm hands the sign out up only from the question or a retry, never twice", arguments: [
        (Change.idle, false),
        (.confirmingSignOut, true),
        (.signingOut, false),
        (.leaving, false),
        (.failed, false),
        (.signOutFailed, true),
    ])
    func confirmButtonTapped(from: Change, signsOut: Bool) async {
        var state = makeState()
        state.account.accountChange = from
        let store = makeStore(state: state)

        await store.send(.account(.confirmSignOutButtonTapped))
        if signsOut {
            await store.receive(\.account.delegate)
            await store.receive(\.delegate, .signOutButtonTapped)
        }
    }

    @Test("Starting another change clears only a failure, and keeps an open question open", arguments: [
        (Change.idle, Change.idle),
        (.confirmingSignOut, .confirmingSignOut),
        (.signingOut, .signingOut),
        (.leaving, .leaving),
        (.failed, .idle),
        (.signOutFailed, .confirmingSignOut),
    ])
    func clearFailure(from: Change, expected: Change) async {
        var state = makeState()
        state.account.accountChange = from
        let store = makeStore(state: state)

        if from == expected {
            await store.send(.account(.failureCleared))
        } else {
            await store.send(.account(.failureCleared)) { $0.account.accountChange = expected }
        }
    }

    @Test("A failed sign out keeps its question up for a retry, any other failure leaves nothing open", arguments: [
        (Change.idle, Change.failed),
        (.confirmingSignOut, .failed),
        (.signingOut, .signOutFailed),
        (.leaving, .failed),
        (.failed, .failed),
        (.signOutFailed, .failed),
    ])
    func accountChangeFailed(from: Change, expected: Change) async {
        var state = makeState()
        state.account.accountChange = from
        let store = makeStore(state: state)

        if from == expected {
            await store.send(.account(.changeFailed))
        } else {
            await store.send(.account(.changeFailed)) { $0.account.accountChange = expected }
        }
    }
}
