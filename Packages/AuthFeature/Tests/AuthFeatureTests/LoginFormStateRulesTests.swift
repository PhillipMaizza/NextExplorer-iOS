@testable import AuthFeature
import Testing

struct LoginFormStateRulesTests {
    @Test("Each field is marked invalid only by its own highlight or by both", arguments: [
        (LoginFormFeature.InvalidFieldHighlight.none, false, false),
        (.identifier, true, false),
        (.password, false, true),
        (.identifierAndPassword, true, true),
    ])
    func highlightMarksTheRightFields(
        highlight: LoginFormFeature.InvalidFieldHighlight,
        identifier: Bool,
        password: Bool
    ) {
        #expect(highlight.isIdentifierInvalid == identifier)
        #expect(highlight.isPasswordInvalid == password)
    }

    @Test(
        "The form counts as signed in after a password sign in or a second factor, and not while either runs",
        arguments: [
            (LoginFormFeature.SubmitPhase.success, LoginFormFeature.SubmitPhase.idle, true),
            (.idle, .success, true),
            (.submitting, .idle, false),
            (.idle, .idle, false),
        ]
    )
    func signedInFollowsEitherSuccess(
        submit: LoginFormFeature.SubmitPhase,
        secondFactor: LoginFormFeature.SubmitPhase,
        isSignedIn: Bool
    ) {
        var state = LoginFormFeature.State()
        state.submitPhase = submit
        state.secondFactor.phase = secondFactor

        #expect(state.hasSignedIn == isSignedIn)
    }
}
