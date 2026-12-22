import DesignSystem
import Localization
import SwiftUI

extension TwoFactorFeature.PasswordAction {
    var title: String {
        switch self {
        case .newRecoveryCodes: L10n.TwoFactor.newCodesButton
        case .turnOff: L10n.TwoFactor.navigationTitle
        }
    }

    var message: String {
        switch self {
        case .newRecoveryCodes: L10n.TwoFactor.passwordNewCodesIntro
        case .turnOff: L10n.TwoFactor.passwordTurnOffIntro
        }
    }

    var noteKind: DSNote.Kind {
        switch self {
        case .newRecoveryCodes: .info
        case .turnOff: .warning
        }
    }

    var confirmStyle: DSButtonStyle {
        switch self {
        case .newRecoveryCodes: .primary
        case .turnOff: .failure
        }
    }

    var confirmTitle: String {
        switch self {
        case .newRecoveryCodes: L10n.TwoFactor.passwordConfirmButton
        case .turnOff: L10n.TwoFactor.turnOffButton
        }
    }
}

extension TwoFactorFeature.Phase {
    struct Status {
        let title: String
        let detail: String
        let fill: Color
        let tint: Color
    }

    var status: Status? {
        switch self {
        case .off:
            Status(
                title: L10n.TwoFactor.offTitle,
                detail: L10n.TwoFactor.offIntro,
                fill: .regularTagGrayFill,
                tint: .regularTagGray
            )
        case let .on(recoveryCodesLeft):
            Status(
                title: L10n.TwoFactor.onTitle,
                detail: L10n.TwoFactor.recoveryCodesLeft(recoveryCodesLeft),
                fill: .positiveText.opacity(.opacityFaint),
                tint: .positiveText
            )
        case .loading, .failed, .enrolling, .showingRecoveryCodes:
            nil
        }
    }

    func title(prompt: TwoFactorFeature.PasswordPrompt?) -> String {
        if case .showingRecoveryCodes = self {
            return L10n.TwoFactor.recoveryTitle
        }
        if prompt?.action == .newRecoveryCodes {
            return L10n.TwoFactor.newCodesButton
        }
        return L10n.TwoFactor.navigationTitle
    }

    func message(prompt: TwoFactorFeature.PasswordPrompt?) -> String? {
        if let prompt {
            return prompt.action.message
        }
        switch self {
        case .enrolling: return L10n.TwoFactor.enrollIntro
        case .showingRecoveryCodes: return L10n.TwoFactor.recoveryIntro
        case .loading, .failed, .off, .on: return nil
        }
    }

    var confirmTitle: String? {
        switch self {
        case .failed: L10n.Common.retry
        case .off: L10n.TwoFactor.turnOnButton
        case .on: L10n.Common.done
        case .loading, .enrolling, .showingRecoveryCodes: nil
        }
    }

    var cancelTitle: String? {
        switch self {
        case .loading, .failed, .off: L10n.Common.close
        case .on, .enrolling, .showingRecoveryCodes: nil
        }
    }
}
