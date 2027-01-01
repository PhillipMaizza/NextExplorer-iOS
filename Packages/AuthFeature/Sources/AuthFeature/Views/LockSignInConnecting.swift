import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct LockSignInConnecting: View {
    let locked: LockedSignIn
    let connectionPhase: LoginFormFeature.ConnectionPhase
    let errorMessage: String?
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: .space24) {
            LockSignInHeader(locked: locked)
            if connectionPhase == .failure {
                if let errorMessage, !errorMessage.isEmpty {
                    DSNote(errorMessage, kind: .error)
                }
                Button(L10n.Common.retry, action: onRetry)
                    .buttonStyle(.ds(.primary, width: .full))
            } else {
                DSSpinner()
                    .accessibilityLabel(L10n.Common.loading)
            }
        }
        .padding(.horizontal, .space24)
        .padding(.top, .space32)
        .frame(maxWidth: .infinity)
    }
}

#Preview("Connecting") {
    LockSignInConnecting(
        locked: LockedSignIn(account: LockFeature.State.preview(authMode: .local).account) {},
        connectionPhase: .testing,
        errorMessage: nil,
        onRetry: {}
    )
}

#Preview("Connection failed, dark") {
    LockSignInConnecting(
        locked: LockedSignIn(account: LockFeature.State.preview(authMode: .local).account) {},
        connectionPhase: .failure,
        errorMessage: L10n.Error.offline,
        onRetry: {}
    )
    .preferredColorScheme(.dark)
}
