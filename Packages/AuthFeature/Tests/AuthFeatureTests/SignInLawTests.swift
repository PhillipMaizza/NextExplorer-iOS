import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SignInLawTests {
    @Test(arguments: [
        ChangeLaw<LockFeature>(
            \.ssoResponse, state: LockFeature.State.preview(authMode: .oidc), path: [.ssoButtonTapped]
        ) { values, held in
            values.authClient.loginOIDC = { _, _ in
                try await held()
                throw AuthClientError.oidcCancelled
            }
        },
    ])
    func unlocking(_ law: ChangeLaw<LockFeature>) async {
        await law.check(LockFeature(), failure: AuthClientError.oidcFailed(LawFailure.text))
    }

    @Test(arguments: [
        ChangeLaw<SecondFactorFeature>(
            \.delegate.failed,
            state: SecondFactorFeature.State(serverURL: TestHost.serverURL, code: "abcd-1234", codeMode: .recovery),
            path: [.codeSubmitButtonTapped]
        ) { values, held in
            values.authClient.loginTOTP = { _, _ in
                try await held()
                throw AuthClientError.invalidCode
            }
        },
    ])
    func secondFactor(_ law: ChangeLaw<SecondFactorFeature>) async {
        await law.check(SecondFactorFeature(), failure: AuthClientError.network(LawFailure.text))
    }
}
