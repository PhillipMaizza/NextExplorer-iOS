#if os(macOS)
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Mac button styles")
    struct MacButtonStyleTests {
        @Test("a destructive role turns a neutral button's label red, never a filled one's")
        func destructiveRoleColoursOnlyNeutralLabels() {
            #expect(DSButtonStyle.secondary
                .regularForeground(isDestructive: true, tone: .neutral) == .buttonNegativeText)
            #expect(DSButtonStyle.secondary
                .regularForeground(isDestructive: false, tone: .neutral) == .regularChromeText)
            #expect(DSButtonStyle.primary.regularForeground(isDestructive: true, tone: .neutral) == .onAccent)
            #expect(DSButtonStyle.failure.regularForeground(isDestructive: true, tone: .neutral) == .white)
        }

        @Test("a secondary button takes its tone's colour, and a destructive role overrides it")
        func secondaryToneColoursTheLabel() {
            #expect(DSButtonStyle.secondary
                .regularForeground(isDestructive: false, tone: .accent) == .buttonAccentText)
            #expect(DSButtonStyle.secondary
                .regularForeground(isDestructive: true, tone: .accent) == .buttonNegativeText)
        }
    }
#endif
