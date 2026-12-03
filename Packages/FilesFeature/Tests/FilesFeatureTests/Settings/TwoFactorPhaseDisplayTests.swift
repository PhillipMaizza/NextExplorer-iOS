import CoreModels
import DesignSystem
@testable import FilesFeature
import Localization
import Testing
import TestUtils

struct TwoFactorPhaseDisplayTests {
    private typealias Prompt = TwoFactorFeature.PasswordPrompt
    private typealias Phase = TwoFactorFeature.Phase

    private static let enrolling = Phase.enrolling(TwoFactorSetup(secret: TestFile.aText, uri: TestFile.bText))
    private static let allPhases: [Phase] = [
        .loading,
        .failed(TestFailure.offline),
        .off,
        .on(recoveryCodesLeft: 3),
        enrolling,
        .showingRecoveryCodes([]),
    ]

    @Test(arguments: [
        (
            TwoFactorFeature.PasswordAction.newRecoveryCodes,
            L10n.TwoFactor.newCodesButton,
            L10n.TwoFactor.passwordNewCodesIntro,
            DSButtonStyle.primary
        ),
        (.turnOff, L10n.TwoFactor.navigationTitle, L10n.TwoFactor.passwordTurnOffIntro, .failure),
    ])
    func passwordActionCopy(
        action: TwoFactorFeature.PasswordAction,
        title: String,
        message: String,
        confirmStyle: DSButtonStyle
    ) {
        #expect(action.title == title)
        #expect(action.message == message)
        #expect(action.confirmStyle == confirmStyle)
    }

    @Test(arguments: allPhases)
    func promptOverridesEveryPhaseExceptRecoveryCodesTitle(phase: TwoFactorFeature.Phase) {
        for action in [TwoFactorFeature.PasswordAction.newRecoveryCodes, .turnOff] {
            let prompt = Prompt(action: action)
            let expectedTitle: String = if case .showingRecoveryCodes = phase {
                L10n.TwoFactor.recoveryTitle
            } else {
                action == .newRecoveryCodes ? L10n.TwoFactor.newCodesButton : L10n.TwoFactor.navigationTitle
            }
            #expect(phase.title(prompt: prompt) == expectedTitle)
            #expect(phase.message(prompt: prompt) == action.message)
        }
    }

    @Test(arguments: zip(allPhases, [
        (L10n.TwoFactor.navigationTitle, String?.none),
        (L10n.TwoFactor.navigationTitle, nil),
        (L10n.TwoFactor.navigationTitle, nil),
        (L10n.TwoFactor.navigationTitle, nil),
        (L10n.TwoFactor.navigationTitle, L10n.TwoFactor.enrollIntro),
        (L10n.TwoFactor.recoveryTitle, L10n.TwoFactor.recoveryIntro),
    ]))
    func phaseCopyWithoutPrompt(phase: TwoFactorFeature.Phase, copy: (String, String?)) {
        #expect(phase.title(prompt: nil) == copy.0)
        #expect(phase.message(prompt: nil) == copy.1)
    }

    @Test(arguments: zip(allPhases, [
        String?.none,
        nil,
        L10n.TwoFactor.offTitle,
        L10n.TwoFactor.onTitle,
        nil,
        nil,
    ]))
    func onlyOffAndOnShowAStatusBox(phase: TwoFactorFeature.Phase, statusTitle: String?) {
        #expect(phase.status?.title == statusTitle)
    }

    @Test
    func onStatusCountsRecoveryCodesLeft() {
        #expect(Phase.on(recoveryCodesLeft: 3).status?.detail == L10n.TwoFactor.recoveryCodesLeft(3))
        #expect(Phase.off.status?.detail == L10n.TwoFactor.offIntro)
    }

    @Test(arguments: zip(allPhases, [
        (String?.none, String?.some(L10n.Common.close)),
        (L10n.Common.retry, L10n.Common.close),
        (L10n.TwoFactor.turnOnButton, L10n.Common.close),
        (L10n.Common.done, nil),
        (nil, nil),
        (nil, nil),
    ]))
    func sheetButtons(phase: TwoFactorFeature.Phase, buttons: (String?, String?)) {
        #expect(phase.confirmTitle == buttons.0)
        #expect(phase.cancelTitle == buttons.1)
    }
}
