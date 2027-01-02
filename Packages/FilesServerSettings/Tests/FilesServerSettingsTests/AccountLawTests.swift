import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import ReducerLaws
import Testing
import TestUtils

enum LawError {
    static let refused = FilesClientError.serverMessage(statusCode: 409, message: LawFailure.text)
}

@Suite(.isolatedDependencies)
@MainActor
struct AccountLawTests {
    private nonisolated static func twoFactor(
        _ phase: TwoFactorFeature.Phase,
        asking action: TwoFactorFeature.PasswordAction? = nil,
        code: String = ""
    ) -> TwoFactorFeature.State {
        var state = TwoFactorFeature.State(serverURL: TestHost.serverURL, phase: phase)
        state.code = code
        state.passwordPrompt = action.map { .init(action: $0) }
        state.promptPassword = TestUser.alice
        return state
    }

    private nonisolated static let twoFactorChanges = [
        ChangeLaw<TwoFactorFeature>(
            \.setupResponse, state: twoFactor(.off), path: [.turnOnButtonTapped]
        ) { values, held in
            values.filesClient.beginTwoFactorSetup = { _ in
                try await held()
                return TwoFactorSetup(secret: "", uri: "")
            }
        },
        ChangeLaw<TwoFactorFeature>(
            \.confirmResponse,
            state: twoFactor(.enrolling(TwoFactorSetup(secret: "", uri: "")), code: "123456"),
            path: [.confirmButtonTapped]
        ) { values, held in
            values.filesClient.confirmTwoFactorSetup = { _, _ in
                try await held()
                return []
            }
        },
        ChangeLaw<TwoFactorFeature>(
            \.recoveryCodesResponse,
            state: twoFactor(.on(recoveryCodesLeft: 1), asking: .newRecoveryCodes),
            path: [.passwordPromptConfirmed]
        ) { values, held in
            values.filesClient.replaceRecoveryCodes = { _, _ in
                try await held()
                return []
            }
        },
        ChangeLaw<TwoFactorFeature>(
            \.disableResponse,
            state: twoFactor(.on(recoveryCodesLeft: 1), asking: .turnOff),
            path: [.passwordPromptConfirmed]
        ) { values, held in
            values.filesClient.disableTwoFactor = { _, _ in try await held() }
        },
    ]

    @Test(arguments: twoFactorChanges)
    func twoFactor(_ law: ChangeLaw<TwoFactorFeature>) async {
        await law.check(TwoFactorFeature(), failure: LawError.refused)
    }

    private nonisolated static func password(_ mode: ChangePasswordFeature.Mode) -> ChangePasswordFeature.State {
        var state = ChangePasswordFeature.State(serverURL: TestHost.serverURL, mode: mode)
        state.currentPassword = "old one"
        state.newPassword = "long enough"
        state.confirmPassword = "long enough"
        return state
    }

    @Test(arguments: [
        ChangeLaw<ChangePasswordFeature>(
            \.response, state: password(.change), path: [.submitButtonTapped]
        ) { values, held in
            values.filesClient.changeOwnPassword = { _, _, _ in try await held() }
        },
        ChangeLaw<ChangePasswordFeature>(
            \.response, state: password(.add), path: [.submitButtonTapped]
        ) { values, held in
            values.filesClient.addOwnPassword = { _, _ in try await held() }
        },
    ])
    func password(_ law: ChangeLaw<ChangePasswordFeature>) async {
        await law.check(ChangePasswordFeature(), failure: LawError.refused)
    }
}
