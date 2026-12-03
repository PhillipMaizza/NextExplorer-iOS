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
    @Test("Only the current step is selected", arguments: [
        (LoginStepState.current, true),
        (.done, false),
        (.upcoming, false),
    ])
    func selection(state: LoginStepState, isSelected: Bool) {
        #expect(state.isSelected == isSelected)
    }

    @Test("Submit button turns red only on failure", arguments: [
        (LoginFormFeature.SubmitPhase.idle, false),
        (.submitting, false),
        (.success, false),
        (.failure, true)
    ])
    func submitStyle(phase: LoginFormFeature.SubmitPhase, isFailure: Bool) {
        #expect((phase.buttonStyle == .failure) == isFailure)
    }

    @Test("SSO button is outlined unless it is the only way in or has succeeded", arguments: [
        (LoginFormFeature.OIDCPhase.idle, false, false),
        (.idle, true, true),
        (.authenticating, false, false),
        (.success, false, true)
    ])
    func ssoStyle(phase: LoginFormFeature.OIDCPhase, isSSOOnly: Bool, isPrimary: Bool) {
        #expect((phase.buttonStyle(isSSOOnly: isSSOOnly) == .primary) == isPrimary)
    }

    @Test("Connection test button shows the outcome", arguments: [
        (LoginFormFeature.ConnectionPhase.idle, DSButtonStyle.primary),
        (.testing, .primary),
        (.success, .success),
        (.failure, .failure),
    ])
    func connectionStyle(phase: LoginFormFeature.ConnectionPhase, expected: DSButtonStyle) {
        #expect(phase.buttonStyle == expected)
    }

    @Test("Code mode explains itself and offers the other mode", arguments: [
        (LoginFormFeature.CodeMode.authenticator, L10n.Login.codeIntroAuthenticator, L10n.Login.codeUseRecovery),
        (.recovery, L10n.Login.codeIntroRecovery, L10n.Login.codeUseAuthenticator),
    ])
    func codeModeCopy(mode: LoginFormFeature.CodeMode, intro: String, switchTitle: String) {
        #expect(mode.intro == intro)
        #expect(mode.switchTitle == switchTitle)
    }

    @Test("Each scheme suggests a host it is usually used with", arguments: LoginFormFeature.URLScheme.allCases)
    func hostPlaceholder(scheme: LoginFormFeature.URLScheme) {
        let expected = scheme == .https ? "nextexplorer.example.com" : "192.168.1.50:3000"
        #expect(scheme.hostPlaceholder == expected)
    }
}
