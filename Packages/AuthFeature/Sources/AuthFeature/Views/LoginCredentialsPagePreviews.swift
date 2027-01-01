import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

@MainActor
private func credentialsPreview(
    local: Bool,
    sso: Bool,
    error: String? = nil,
    presentation: LoginPresentation = .firstLaunch
) -> some View {
    LoginCredentialsPage(
        store: Store(
            initialState: LoginFormFeature.State(
                currentPage: .credentials,
                connectionPhase: .success,
                host: SampleServer.host,
                authStatus: AuthStatus(localEnabled: local, oidcEnabled: sso)
            )
        ) { LoginFormFeature() },
        horizontalSizeClass: presentation.isAddAccount ? .regular : .compact,
        identifierShakeTrigger: 0,
        passwordShakeTrigger: 0,
        isIdentifierFieldInvalid: error != nil,
        isPasswordFieldInvalid: error != nil,
        displayedErrorMessage: error,
        submitButtonRect: .constant(.zero),
        ssoButtonRect: .constant(.zero),
        presentation: presentation
    )
    .environment(\.screen, presentation.isAddAccount ? .padPortrait : .phone)
}

#Preview("Password") {
    credentialsPreview(local: true, sso: false)
}

#Preview("Password and SSO") {
    credentialsPreview(local: true, sso: true)
}

#Preview("SSO only") {
    credentialsPreview(local: false, sso: true)
}

#Preview("Error") {
    credentialsPreview(local: true, sso: false, error: L10n.Login.portHint)
}

#Preview("Add Account dialog") {
    credentialsPreview(local: true, sso: true, presentation: .addAccount(onClose: {}))
        .padding(.space24)
        .frame(width: 440)
}
