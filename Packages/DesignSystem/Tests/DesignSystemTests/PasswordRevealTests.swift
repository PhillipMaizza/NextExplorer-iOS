@testable import DesignSystem
import Localization
import Testing

struct PasswordRevealTests {
    struct Case: Sendable {
        let reveal: PasswordReveal
        let isRevealed: Bool
        let toggled: PasswordReveal
        let toggleLabel: String
    }

    @Test(
        "Each reveal state reports itself, flips on toggle and labels the button for the next tap",
        arguments: [
            Case(reveal: .hidden, isRevealed: false, toggled: .revealed, toggleLabel: L10n.Login.showPassword),
            Case(reveal: .revealed, isRevealed: true, toggled: .hidden, toggleLabel: L10n.Login.hidePassword),
        ]
    )
    func presentation(_ testCase: Case) {
        var reveal = testCase.reveal
        #expect(reveal.isRevealed == testCase.isRevealed)
        #expect(reveal.toggled == testCase.toggled)
        #expect(reveal.toggleLabel == testCase.toggleLabel)
        reveal.toggle()
        #expect(reveal == testCase.toggled)
    }

    @Test("The cases above cover every reveal state")
    func coversEveryCase() {
        #expect(PasswordReveal.allCases.count == 2)
    }
}
