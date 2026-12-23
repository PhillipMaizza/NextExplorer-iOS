@testable import DesignSystem
import SwiftUI
import Testing

@MainActor
struct DSAlertSheetRoleTests {
    @Test(arguments: [
        (DSAlertSheet.Role.standard, EmptyGuideTile.Tone.accent, KeyboardShortcut?.some(.defaultAction)),
        (.reversible, .accent, nil),
        (.destructive, .negative, nil),
        (.destructiveEitherWay, .negative, nil),
    ])
    func aWarningIsRedOnlyWhenItsButtonIsAndReturnNeverConfirmsARisk(
        role: DSAlertSheet.Role,
        tone: EmptyGuideTile.Tone,
        shortcut: KeyboardShortcut?
    ) {
        #expect(role.headerTone(for: .warning) == tone)
        #expect(role.confirmShortcut == shortcut)
    }
}
