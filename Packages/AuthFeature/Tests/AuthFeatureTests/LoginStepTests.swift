@testable import AuthFeature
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
