#if os(macOS)
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Mac button styles")
    struct MacButtonStyleTests {
        @Test("a destructive role turns a neutral button's label red, never a filled one's")
        func destructiveRoleColoursOnlyNeutralLabels() {
            #expect(DSButtonStyle.secondary
                .labelColor(isDestructive: true, tone: .neutral) == .negativeText)
            #expect(DSButtonStyle.secondary
                .labelColor(isDestructive: false, tone: .neutral) == .regularChromeText)
            #expect(DSButtonStyle.primary.labelColor(isDestructive: true, tone: .neutral) == .onAccent)
            #expect(DSButtonStyle.failure.labelColor(isDestructive: true, tone: .neutral) == .white)
        }

        @Test("a secondary button takes its tone's colour, and a destructive role overrides it")
        func secondaryToneColoursTheLabel() {
            #expect(DSButtonStyle.secondary
                .labelColor(isDestructive: false, tone: .accent) == .accentText)
            #expect(DSButtonStyle.secondary
                .labelColor(isDestructive: true, tone: .accent) == .negativeText)
        }
    }
#endif
