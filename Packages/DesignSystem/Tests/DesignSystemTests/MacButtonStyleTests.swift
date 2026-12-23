#if os(macOS)
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Mac button styles")
    struct MacButtonStyleTests {
        private struct Case: Sendable, CustomTestStringConvertible {
            let style: DSButtonStyle
            let isDestructive: Bool
            let tone: ButtonTone
            let expected: Color

            var testDescription: String {
                "\(style) \(tone) destructive: \(isDestructive)"
            }
        }

        @Test(
            "a secondary button takes its tone's colour, a destructive role turns a neutral label red, never a filled one's",
            arguments: [
                Case(style: .secondary, isDestructive: true, tone: .neutral, expected: .negativeText),
                Case(style: .secondary, isDestructive: false, tone: .neutral, expected: .regularChromeText),
                Case(style: .primary, isDestructive: true, tone: .neutral, expected: .onAccent),
                Case(style: .failure, isDestructive: true, tone: .neutral, expected: .white),
                Case(style: .secondary, isDestructive: false, tone: .accent, expected: .accentText),
                Case(style: .secondary, isDestructive: true, tone: .accent, expected: .negativeText),
            ]
        )
        private func labelColour(testCase: Case) {
            #expect(testCase.style
                .labelColor(isDestructive: testCase.isDestructive, tone: testCase.tone) == testCase.expected)
        }
    }
#endif
