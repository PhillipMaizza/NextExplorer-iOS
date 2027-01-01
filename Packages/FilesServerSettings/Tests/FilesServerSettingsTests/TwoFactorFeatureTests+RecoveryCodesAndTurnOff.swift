import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

extension TwoFactorFeatureTests {
    @Test
    func aPasswordTypedWithNoPromptOpenIsDropped() async {
        let store = makeStore(phase: .on(recoveryCodesLeft: 1), replace: { [codes] in codes })

        await store.send(.binding(.set(\.promptPassword, TestAccount.password)))

        #expect(store.state.promptPassword.isEmpty)
        #expect(store.state.passwordPrompt == nil)
    }

    @Test
    func newRecoveryCodesAskForThePasswordFirstAndNeedOneToConfirm() async {
        let store = makeStore(phase: .on(recoveryCodesLeft: 1), replace: { [codes] in codes })

        await store.send(.newRecoveryCodesButtonTapped) { $0.passwordPrompt = .init(action: .newRecoveryCodes) }
        #expect(!store.state.isPasswordPromptConfirmEnabled)
        await store.send(.passwordPromptConfirmed)
        #expect(replaceCalls.value.isEmpty)
    }

    @Test
    func newRecoveryCodesSendThePasswordAndShowTheNewCodes() async {
        let store = makeStore(phase: .on(recoveryCodesLeft: 1), replace: { [codes] in codes })

        await store.send(.newRecoveryCodesButtonTapped) { $0.passwordPrompt = .init(action: .newRecoveryCodes) }
        await store
            .send(.binding(.set(\.promptPassword, TestAccount.password))) {
                $0.passwordPrompt?.password = TestAccount.password
            }
        await store.send(.passwordPromptConfirmed) { $0.isWorking = true }
        await store.receive(\.recoveryCodesResponse.success) {
            $0.isWorking = false
            $0.passwordPrompt = nil
            $0.phase = .showingRecoveryCodes(codes)
        }
        #expect(replaceCalls.value == [TestAccount.password])
        #expect(disableCalls.value.isEmpty)
    }

    @Test
    func aWrongPasswordKeepsThePromptOpenWithTheMessage() async {
        let failure = wrongPassword
        let store = makeStore(phase: .on(recoveryCodesLeft: 1), replace: { throw failure })

        await store.send(.newRecoveryCodesButtonTapped) { $0.passwordPrompt = .init(action: .newRecoveryCodes) }
        await store
            .send(.binding(.set(\.promptPassword, TestAccount.rejectedPassword))) {
                $0.passwordPrompt?.password = TestAccount.rejectedPassword
            }
        await store.send(.passwordPromptConfirmed) { $0.isWorking = true }
        await store.receive(\.recoveryCodesResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = TestFailure.incorrectPassword
        }
        #expect(store.state.passwordPrompt?.password == TestAccount.rejectedPassword)
        #expect(store.state.phase == .on(recoveryCodesLeft: 1))
    }

    @Test
    func turningOffSendsThePasswordAndLandsOnOff() async {
        let store = makeStore(phase: .on(recoveryCodesLeft: 4), disable: {})

        await store.send(.turnOffButtonTapped) { $0.passwordPrompt = .init(action: .turnOff) }
        await store
            .send(.binding(.set(\.promptPassword, TestAccount.password))) {
                $0.passwordPrompt?.password = TestAccount.password
            }
        await store.send(.passwordPromptConfirmed) { $0.isWorking = true }
        await store.receive(\.disableResponse.success) {
            $0.isWorking = false
            $0.passwordPrompt = nil
            $0.phase = .off
        }
        #expect(disableCalls.value == [TestAccount.password])
        #expect(replaceCalls.value.isEmpty)
    }

    @Test
    func aWrongPasswordWhenTurningOffLeavesItOn() async {
        let failure = wrongPassword
        let store = makeStore(phase: .on(recoveryCodesLeft: 4), disable: { throw failure })

        await store.send(.turnOffButtonTapped) { $0.passwordPrompt = .init(action: .turnOff) }
        await store
            .send(.binding(.set(\.promptPassword, TestAccount.rejectedPassword))) {
                $0.passwordPrompt?.password = TestAccount.rejectedPassword
            }
        await store.send(.passwordPromptConfirmed) { $0.isWorking = true }
        await store.receive(\.disableResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = TestFailure.incorrectPassword
        }
        #expect(store.state.phase == .on(recoveryCodesLeft: 4))
    }

    @Test
    func cancellingThePromptClearsItAndTheError() async {
        let store = makeStore(phase: .on(recoveryCodesLeft: 4), initial: {
            $0.passwordPrompt = .init(action: .turnOff)
            $0.errorMessage = "x"
        })

        await store.send(.passwordPromptCancelled) {
            $0.passwordPrompt = nil
            $0.errorMessage = nil
        }
    }

    @Test
    func cancellingThePromptWhileTurningOffDropsTheAnswer() async {
        let gate = AsyncGate()
        let store = makeStore(phase: .on(recoveryCodesLeft: 4), disable: { try await gate.wait() })

        await store.send(.turnOffButtonTapped) { $0.passwordPrompt = .init(action: .turnOff) }
        await store
            .send(.binding(.set(\.promptPassword, TestAccount.password))) {
                $0.passwordPrompt?.password = TestAccount.password
            }
        await store.send(.passwordPromptConfirmed) { $0.isWorking = true }
        await store.send(.passwordPromptCancelled) {
            $0.passwordPrompt = nil
            $0.isWorking = false
        }
        await store.finish()
        #expect(store.state.phase == .on(recoveryCodesLeft: 4))
    }

    @Test
    func thePromptCannotBeOpenedWhileOff() async {
        let store = makeStore(phase: .off)

        await store.send(.turnOffButtonTapped)
        await store.send(.newRecoveryCodesButtonTapped)
    }

    @Test
    func thePromptCannotBeOpenedWhileWorking() async {
        let store = makeStore(phase: .on(recoveryCodesLeft: 1), initial: { $0.isWorking = true })

        await store.send(.turnOffButtonTapped)
        await store.send(.newRecoveryCodesButtonTapped)
    }
}
