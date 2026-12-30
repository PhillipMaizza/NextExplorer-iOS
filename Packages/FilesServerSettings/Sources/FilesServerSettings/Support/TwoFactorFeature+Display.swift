import DesignSystem
import Localization
import SwiftUI

extension TwoFactorFeature {
    static let lowRecoveryCodes = 2
}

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
