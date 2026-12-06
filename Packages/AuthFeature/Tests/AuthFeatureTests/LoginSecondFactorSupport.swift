import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import Testing
import TestUtils

struct SecondFactorTOTPCall: Equatable, Sendable {
    let url: String
    let code: String
}

@MainActor
protocol LoginSecondFactorSupport {}

extension LoginSecondFactorSupport {
    static var identifier: String {
        TestUser.asmith
    }

    static var password: String {
        TestAccount.password
    }

    var user: User {
        User(id: "1", username: TestUser.asmith, email: nil, roles: [])
    }

    func secondFactorState(
        code: String = "",
        mode: LoginFormFeature.CodeMode = .authenticator,
        submitPhase: LoginFormFeature.SubmitPhase = .idle
    ) -> LoginFormFeature.State {
        LoginFormFeature.State(
            currentPage: .secondFactor,
            host: LoginFormTestSupport.host,
            identifier: Self.identifier,
            password: Self.password,
            code: code,
            codeMode: mode,
            submitPhase: submitPhase,
            authStatus: LoginFormTestSupport.passwordOnly
        )
    }

    func expectNoSecrets(in store: LoginFormTestSupport.Store, extra: [String] = []) {
        let log = store.state.diagnostics.rendered(header: [])
        for secret in [Self.password, Self.identifier, LoginFormTestSupport.host] + extra {
            #expect(!log.contains(secret), "the log must not contain \(secret)")
        }
    }
}
