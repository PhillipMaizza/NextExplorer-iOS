@testable import AuthFeature
import DesignSystem
import Localization
import Testing

@Suite("LoginStep")
struct LoginStepTests {
    @Test("Code is listed only once the server asks for it")
    func visibleSteps() {
        #expect(LoginStep.visible(on: .server) == [.server, .logIn])
        #expect(LoginStep.visible(on: .credentials) == [.server, .logIn])
        #expect(LoginStep.visible(on: .secondFactor) == [.server, .logIn, .code])
    }

    @Test("Earlier steps are done, the page's own step is current, later ones upcoming")
    func states() {
        let current = LoginStep(page: .credentials)
        #expect(LoginStep.server.state(current: current) == .done)
        #expect(LoginStep.logIn.state(current: current) == .current)
        #expect(LoginStep.code.state(current: current) == .upcoming)
    }
}

@Suite("LoginPhase display")
struct LoginPhaseDisplayTests {
    @Test("SSO button is outlined unless it is the only way in, and turns green once it has succeeded", arguments: [
        (LoginFormFeature.OIDCPhase.idle, false, DSButtonStyle.secondary),
        (.idle, true, .primary),
        (.authenticating, false, .secondary),
        (.success, false, .success),
        (.success, true, .success),
    ])
    func ssoStyle(phase: LoginFormFeature.OIDCPhase, isSSOOnly: Bool, style: DSButtonStyle) {
        #expect(phase.buttonStyle(isSSOOnly: isSSOOnly) == style)
    }
}
