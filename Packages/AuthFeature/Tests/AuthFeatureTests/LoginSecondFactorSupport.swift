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
        submitPhase: LoginFormFeature.SubmitPhase = .idle,
        page: LoginFormFeature.Page = .secondFactor
    ) -> LoginFormFeature.State {
        LoginFormFeature.State(
            currentPage: page,
            host: LoginFormTestSupport.host,
            identifier: Self.identifier,
            password: Self.password,
            secondFactor: SecondFactorFeature.State(
                serverURL: page == .secondFactor ? URL(string: LoginFormTestSupport.serverURL) : nil,
                code: code,
                codeMode: mode,
                phase: submitPhase
            ),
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
