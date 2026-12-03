import CoreModels
import DesignSystem
@testable import FilesFeature
import Localization
import SwiftUI
import Testing

@MainActor
struct SettingsDisplayTests {
    @Test(arguments: [
        (ActivityOutcome.ok, L10n.ActivityLog.outcomeOk, DSChip.Tone.green),
        (.refused, L10n.ActivityLog.outcomeRefused, .red),
    ])
    func outcomeTitleAndChip(outcome: ActivityOutcome, title: String, tone: DSChip.Tone) {
        #expect(outcome.title == title)
        #expect(outcome.chipTone == tone)
        #expect(ActivityOutcome?.some(outcome).filterTitle == title)
    }

    @Test
    func noOutcomeFilterReadsAny() {
        #expect(ActivityOutcome?.none.filterTitle == L10n.ActivityLog.anyOutcome)
    }

    @Test(arguments: [
        (ActivityLogFeature.RefreshPhase.idle, false, Color.macChromeText, Color.macButtonRaised),
        (.running, true, .macChromeText, .macButtonRaised),
        (.done, true, .white, .positive),
    ])
    func refreshButtonShrinksWhileBusyAndTurnsGreenWhenDone(
        phase: ActivityLogFeature.RefreshPhase,
        isCompact: Bool,
        foreground: Color,
        fill: Color
    ) {
        #expect(phase.isCompact == isCompact)
        #expect(phase.foreground == foreground)
        #expect(phase.fill == fill)
        #expect(phase.horizontalPadding == (isCompact ? .zero : .space12))
        #expect(phase.labelOpacity == (isCompact ? 0 : 1))
    }

    @Test(arguments: [
        (
            ChangePasswordFeature.Mode.add,
            L10n.ChangePassword.addNavigationTitle,
            L10n.ChangePassword.addIntro,
            L10n.ChangePassword.addSubmitButton
        ),
        (.change, L10n.ChangePassword.navigationTitle, L10n.ChangePassword.intro, L10n.ChangePassword.submitButton),
    ])
    func passwordModeCopy(mode: ChangePasswordFeature.Mode, title: String, intro: String, submit: String) {
        #expect(mode.title == title)
        #expect(mode.intro == intro)
        #expect(mode.submitTitle == submit)
    }

    @Test(arguments: [
        (AppearanceMode.system, ColorScheme.light),
        (.light, .light),
        (.dark, .dark),
    ])
    func swatchDrawsDarkOnlyForDark(mode: AppearanceMode, scheme: ColorScheme) {
        #expect(mode.swatchScheme == scheme)
    }

    @Test(arguments: [
        (FolderSizeMode.off, L10n.FolderSizeSettings.modeOff),
        (.shallow, L10n.FolderSizeSettings.modeShallow),
        (.full, L10n.FolderSizeSettings.modeFull),
    ])
    func folderSizeModeTitle(mode: FolderSizeMode, title: String) {
        #expect(mode.title == title)
    }

    @Test(arguments: [
        (AccessRule.Permission.readWrite, L10n.AccessRules.permissionReadWrite),
        (.readOnly, L10n.AccessRules.permissionReadOnly),
        (.hidden, L10n.AccessRules.permissionHidden),
    ])
    func accessPermissionTitle(permission: AccessRule.Permission, title: String) {
        #expect(permission.title == title)
    }
}
