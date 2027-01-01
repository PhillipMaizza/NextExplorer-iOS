import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
struct UserManagementRecoveryTests: UserManagementTestSupport {
    let calls = LockIsolated<[UserManagementCall]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    private var locked: User {
        makeUser(id: "2", lockedUntil: MockDate.date, twoFactor: true)
    }

    @Test
    func releasingALockRunsAtOnceAndClearsItFromTheUser() async {
        let store = makeStore(loadedState([locked], detail: "2"), resetSecurity: {})

        await store
            .send(.detail(.presented(.securityResetButtonTapped(.lock)))) { $0.detail?.securityResetToConfirm = .lock }
        #expect(store.state.detail?.isConfirmingSecurityReset == false)
        await store.receive(\.detail.presented.securityResetConfirmed) {
            $0.detail?.securityResetToConfirm = nil
            $0.detail?.running.insert(.resettingSecurity)
        }
        await store.receive(\.detail.presented.securityResetResponse) {
            $0.detail?.running.remove(.resettingSecurity)
            $0.detail?.user = locked.afterReset(.lock)
        }
        await store.receive(\.detail.presented.delegate.updated) { $0.users[id: "2"] = locked.afterReset(.lock) }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = DSToastNotice(
            L10n.UserManagement.toastUnlocked,
            serial: 1
        ) }
        #expect(calls.value == [.resetSecurity(userID: "2", reset: .lock)])
        #expect(store.state.users[id: "2"]?.isTwoFactorEnabled == true)
    }

    @Test
    func aTwoFactorResetAsksFirstThenClearsTheSecondFactor() async {
        let store = makeStore(loadedState([locked], detail: "2"), resetSecurity: {})

        await store
            .send(.detail(.presented(.securityResetButtonTapped(.twoFactor)))) {
                $0.detail?.securityResetToConfirm = .twoFactor
            }
        #expect(store.state.detail?.isConfirmingSecurityReset == true)
        #expect(calls.value.isEmpty)
        await store.send(.detail(.presented(.securityResetConfirmed))) {
            $0.detail?.securityResetToConfirm = nil
            $0.detail?.running.insert(.resettingSecurity)
        }
        await store.receive(\.detail.presented.securityResetResponse) {
            $0.detail?.running.remove(.resettingSecurity)
            $0.detail?.user = locked.afterReset(.twoFactor)
        }
        await store.receive(\.detail.presented.delegate.updated) { $0.users[id: "2"] = locked.afterReset(.twoFactor) }
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = DSToastNotice(
            L10n.UserManagement.toastTwoFactorReset,
            serial: 1
        ) }
        #expect(calls.value == [.resetSecurity(userID: "2", reset: .twoFactor)])
        #expect(store.state.users[id: "2"]?.isLocked == true)
    }

    @Test
    func removingPasskeysKeepsTheUserAsItWasAndToasts() async {
        let store = makeStore(loadedState([locked], detail: "2"), resetSecurity: {})

        await store
            .send(.detail(.presented(.securityResetButtonTapped(.passkeys)))) {
                $0.detail?.securityResetToConfirm = .passkeys
            }
        await store.send(.detail(.presented(.securityResetConfirmed))) {
            $0.detail?.securityResetToConfirm = nil
            $0.detail?.running.insert(.resettingSecurity)
        }
        await store.receive(\.detail.presented.securityResetResponse) {
            $0.detail?.running.remove(.resettingSecurity)
        }
        await store.receive(\.detail.presented.delegate.updated)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = DSToastNotice(
            L10n.UserManagement.toastPasskeysRemoved,
            serial: 1
        ) }
        #expect(store.state.users[id: "2"] == locked)
    }

    @Test
    func cancellingTheConfirmationSendsNothing() async {
        let store = makeStore(loadedState([locked], detail: "2"), resetSecurity: {})

        await store
            .send(.detail(.presented(.securityResetButtonTapped(.twoFactor)))) {
                $0.detail?.securityResetToConfirm = .twoFactor
            }
        await store.send(.detail(.presented(.securityResetCancelled))) { $0.detail?.securityResetToConfirm = nil }
        await store.send(.detail(.presented(.securityResetConfirmed)))
        #expect(calls.value.isEmpty)
    }

    @Test
    func aFailureShowsTheServerMessageAndKeepsTheUserUnchanged() async {
        let store = makeStore(loadedState([locked], detail: "2"), resetSecurity: {
            throw FilesClientError.serverMessage(statusCode: 404, message: "User not found")
        })

        await store
            .send(.detail(.presented(.securityResetButtonTapped(.twoFactor)))) {
                $0.detail?.securityResetToConfirm = .twoFactor
            }
        await store.send(.detail(.presented(.securityResetConfirmed))) {
            $0.detail?.securityResetToConfirm = nil
            $0.detail?.running.insert(.resettingSecurity)
        }
        await store.receive(\.detail.presented.securityResetResponse) {
            $0.detail?.running.remove(.resettingSecurity)
            $0.detail?.failure = .init(operation: .resettingSecurity, message: "User not found")
        }
        #expect(store.state.users[id: "2"] == locked)
    }

    @Test
    func closingTheDetailDropsAPendingConfirmation() async {
        var state = loadedState([locked], detail: "2")
        state.detail?.securityResetToConfirm = .passkeys
        let store = makeStore(state)

        await store.send(.detailDismissed) { $0.detail = nil }
    }

    @Test
    func theRecoveryRowsOfferAnUnlockAndTwoFactorOnlyWhileTheyApply() {
        #expect(UserRecoveryRow.rows(for: locked).map(\.reset) == [.lock, .twoFactor, .passkeys])
        #expect(UserRecoveryRow.rows(for: makeUser(id: "3")).map(\.reset) == [.passkeys])
    }
}
