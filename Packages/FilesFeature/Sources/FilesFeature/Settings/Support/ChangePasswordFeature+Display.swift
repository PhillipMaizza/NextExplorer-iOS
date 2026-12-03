import Localization

extension ChangePasswordFeature.Mode {
    var title: String {
        switch self {
        case .add: L10n.ChangePassword.addNavigationTitle
        case .change: L10n.ChangePassword.navigationTitle
        }
    }

    var intro: String {
        switch self {
        case .add: L10n.ChangePassword.addIntro
        case .change: L10n.ChangePassword.intro
        }
    }

    var submitTitle: String {
        switch self {
        case .add: L10n.ChangePassword.addSubmitButton
        case .change: L10n.ChangePassword.submitButton
        }
    }
}

extension ChangePasswordFeature.NewPasswordError {
    var message: String {
        switch self {
        case let .tooShort(minimum): L10n.ChangePassword.errorMinLength(minimum)
        }
    }
}

extension ChangePasswordFeature.ConfirmPasswordError {
    var message: String {
        switch self {
        case .mismatch: L10n.ChangePassword.errorMismatch
        }
    }
}
