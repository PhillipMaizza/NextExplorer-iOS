#if os(macOS)
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Mac button styles")
    struct MacButtonStyleTests {
        @Test("a destructive role turns a neutral button's label red, never a filled one's")
        func destructiveRoleColoursOnlyNeutralLabels() {
            #expect(DSButtonStyle.secondary.regularForeground(isDestructive: true, tone: .neutral) == .negativeText)
            #expect(DSButtonStyle.secondary
                .regularForeground(isDestructive: false, tone: .neutral) == .regularChromeText)
            #expect(DSButtonStyle.primary.regularForeground(isDestructive: true, tone: .neutral) == .onAccent)
            #expect(DSButtonStyle.failure.regularForeground(isDestructive: true, tone: .neutral) == .white)
        }

        @Test("an outline button takes its tone's colour, and a destructive role overrides it")
        func outlineToneColoursTheLabelAndBorder() {
            #expect(DSButtonStyle.outline.regularForeground(isDestructive: false, tone: .success) == .positiveText)
            #expect(DSButtonStyle.outline.regularForeground(isDestructive: true, tone: .success) == .negativeText)
            #expect(DSButtonStyle.outline.regularBorder(isDestructive: false, tone: .neutral) == .regularLine)
            #expect(DSButtonStyle.secondary.regularBorder(isDestructive: false, tone: .success) == .clear)
        }
    }
#endif
