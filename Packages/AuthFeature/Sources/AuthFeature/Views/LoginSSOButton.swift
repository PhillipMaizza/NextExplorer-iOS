import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let iconSize: CGFloat = .iconSmall
}

struct LoginSSOButton: View {
    let phase: LoginFormFeature.OIDCPhase
    let isSSOOnly: Bool
    @Binding var buttonRect: CGRect
    let action: () -> Void

    var body: some View {
        let isCollapsed = phase != .idle
        DSAnimatedButton(
            phase: phase,
            isCollapsed: isCollapsed,
            style: phase == .success || isSSOOnly ? .primary : .outline,
            size: .medium,
            isHitEnabled: !isCollapsed,
            action: action
        ) {
            ZStack {
                switch phase {
                case .idle:
                    HStack(spacing: .space8) {
                        IconKit.person
                            .resizable()
                            .frame(width: Constants.iconSize, height: Constants.iconSize)
                        Text(L10n.Login.ssoButton)
                            .type(.label3)
                    }
                    .foregroundStyle(labelColor)
                case .authenticating:
                    DSSpinner(color: labelColor)
                case .success:
                    IconKit.checkmark
                        .resizable()
                        .frame(width: Constants.iconSize, height: Constants.iconSize)
                        .foregroundStyle(Color.onAccent)
                        .bold()
                }
            }
        }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(LoginCoordinateSpace.root)) }) { newFrame in
            if newFrame != .zero {
                buttonRect = newFrame
            }
        }
    }

    private var labelColor: Color {
        isSSOOnly ? .onAccent : .primaryDS
    }
}

#Preview("Beside a password") {
    LoginSSOButton(phase: .idle, isSSOOnly: false, buttonRect: .constant(.zero), action: {})
        .padding(.space24)
}

#Preview("Only") {
    LoginSSOButton(phase: .idle, isSSOOnly: true, buttonRect: .constant(.zero), action: {})
        .padding(.space24)
}

#Preview("Signing in") {
    LoginSSOButton(phase: .authenticating, isSSOOnly: false, buttonRect: .constant(.zero), action: {})
        .padding(.space24)
}
