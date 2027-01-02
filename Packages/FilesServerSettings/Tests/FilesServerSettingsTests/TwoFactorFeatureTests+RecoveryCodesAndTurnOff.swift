import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

extension TwoFactorFeatureTests {
    @Test("A slow status check from a dropped confirmation never replaces the recovery codes a retry brought")
    func aLateStatusKeepsTheRecoveryCodes() async {
        let statusGate = AsyncGate()
        let attempts = LockIsolated(0)
        let store = makeStore(
            phase: .enrolling(setup),
            status: {
                try await statusGate.wait()
                return TwoFactorStatus(isEnabled: true, recoveryCodesLeft: 2)
            },
            confirm: { [codes] in
                if attempts.withValue({ $0 += 1; return $0 }) == 1 {
                    throw FilesClientError.offline
                }
                return codes
            },
            initial: { $0.code = TestAccount.totpCode }
        )

        await store.send(.confirmButtonTapped) { $0.isWorking = true }
        await store.receive(\.confirmResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = L10n.Error.offline
        }
        await store.send(.confirmButtonTapped) {
            $0.isWorking = true
            $0.errorMessage = nil
        }
        await store.receive(\.confirmResponse.success) {
            $0.isWorking = false
            $0.code = ""
            $0.phase = .showingRecoveryCodes(codes)
        }
        statusGate.open()
        await store.finish()
        #expect(store.state.phase == .showingRecoveryCodes(codes))
    }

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
    func cancellingThePromptWhileTurningOffWaitsForTheAnswer() async {
        let gate = AsyncGate()
        let store = makeStore(phase: .on(recoveryCodesLeft: 4), disable: { try await gate.wait() })

        await store.send(.turnOffButtonTapped) { $0.passwordPrompt = .init(action: .turnOff) }
        await store
            .send(.binding(.set(\.promptPassword, TestAccount.password))) {
                $0.passwordPrompt?.password = TestAccount.password
            }
        await store.send(.passwordPromptConfirmed) { $0.isWorking = true }
        await store.send(.passwordPromptCancelled)
        gate.open()
        await store.receive(\.disableResponse.success) {
            $0.isWorking = false
            $0.passwordPrompt = nil
            $0.phase = .off
        }
    }

    @Test("A turn off whose answer got lost shows what the server holds", arguments: [true, false])
    func aLostTurnOffAnswerAsksTheServer(isStillEnabled: Bool) async {
        let store = makeStore(
            phase: .on(recoveryCodesLeft: 4),
            status: { TwoFactorStatus(isEnabled: isStillEnabled, recoveryCodesLeft: 4) },
            disable: { throw FilesClientError.timedOut },
            initial: {
                $0.passwordPrompt = .init(action: .turnOff)
                $0.passwordPrompt?.password = TestAccount.password
            }
        )

        await store.send(.passwordPromptConfirmed) { $0.isWorking = true }
        await store.receive(\.disableResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = FilesClientError.timedOut.userMessage
        }
        if !isStillEnabled {
            await store.receive(\.statusResponse.success) {
                $0.errorMessage = nil
                $0.passwordPrompt = nil
                $0.phase = .off
            }
        }
        await store.finish()
    }

    @Test("Turning on with a lost answer offers new recovery codes, since the first ones were never shown")
    func aLostTurnOnAnswerOffersNewCodes() async {
        let store = makeStore(
            phase: .enrolling(setup),
            status: { TwoFactorStatus(isEnabled: true, recoveryCodesLeft: 10) },
            confirm: { throw FilesClientError.timedOut },
            initial: { $0.code = TestAccount.totpCode }
        )

        await store.send(.confirmButtonTapped) { $0.isWorking = true }
        await store.receive(\.confirmResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = FilesClientError.timedOut.userMessage
        }
        await store.receive(\.statusResponse.success) {
            $0.errorMessage = nil
            $0.passwordPrompt = .init(action: .newRecoveryCodes)
            $0.phase = .on(recoveryCodesLeft: 10)
        }
    }

    @Test("Coming back to the page never replaces codes, an enrolment or a running request", arguments: [
        (TwoFactorFeature.Phase.showingRecoveryCodes(["a"]), false),
        (.enrolling(TwoFactorSetup(secret: "ABC", uri: "")), false),
        (.on(recoveryCodesLeft: 1), true),
    ])
    func comingBackKeepsTheStep(phase: TwoFactorFeature.Phase, isWorking: Bool) async {
        let store = makeStore(phase: phase, initial: { $0.isWorking = isWorking })

        await store.send(.task)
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
