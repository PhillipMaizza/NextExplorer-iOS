import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    #if os(macOS)
        static let avatarSize: CGFloat = .size72
    #else
        static let avatarSize: CGFloat = .size96
    #endif
}

public struct LockedSignIn {
    let account: AccountSummary
    let onChangeServer: (() -> Void)?
}

struct LockSignInHeader: View {
    let locked: LockedSignIn
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        VStack(spacing: .space8) {
            AvatarView.person(locked.account.displayName, size: Metrics.avatarSize)
                .accessibilityHidden(true)
                .padding(.bottom, .space8)
            Text(locked.account.displayName)
                .type(.headline2, style: .primaryOnSurface)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: .space8) {
                Text(locked.account.serverHost)
                    .type(.body2(.regular), style: .secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let onChangeServer = locked.onChangeServer {
                    Button(action: onChangeServer) {
                        DSChip(text: L10n.Common.change, tone: .amber)
                    }
                    .buttonStyle(DSPressableButtonStyle())
                    .accessibilityValue(locked.account.serverHost)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Lock.changeServerButton)
                }
            }
            if isRegularLayout {
                Text(L10n.Lock.reason)
                    .type(.body2(.regular), style: .secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, .space4)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

#Preview("Header") {
    LockSignInHeader(locked: LockedSignIn(account: LockFeature.State.preview(authMode: .local).account) {})
        .padding()
}

#Preview("Header, dark") {
    LockSignInHeader(locked: LockedSignIn(account: LockFeature.State.preview(authMode: .local).account) {})
        .padding()
        .preferredColorScheme(.dark)
}
