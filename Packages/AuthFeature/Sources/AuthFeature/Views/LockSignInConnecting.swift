import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct LockSignInConnecting: View {
    let locked: LockedSignIn
    let store: StoreOf<LoginFormFeature>
    let errorMessage: String?

    var body: some View {
        VStack(spacing: .space24) {
            LockSignInHeader(locked: locked)
            if store.connectionPhase == .failure {
                if let errorMessage, !errorMessage.isEmpty {
                    DSNote(errorMessage, kind: .error)
                }
                DSButton(L10n.Common.retry, style: .primary, size: .medium) {
                    store.send(.testConnectionButtonTapped)
                }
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
        store: Store(initialState: LoginFormFeature.State(connectionPhase: .testing)) { LoginFormFeature() },
        errorMessage: nil
    )
}

#Preview("Connection failed, dark") {
    LockSignInConnecting(
        locked: LockedSignIn(account: LockFeature.State.preview(authMode: .local).account) {},
        store: Store(initialState: LoginFormFeature.State(connectionPhase: .failure)) { LoginFormFeature() },
        errorMessage: L10n.Error.offline
    )
    .preferredColorScheme(.dark)
}
