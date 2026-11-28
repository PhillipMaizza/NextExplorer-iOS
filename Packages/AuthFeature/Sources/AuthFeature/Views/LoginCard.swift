import DesignSystem
import Localization
import SwiftUI

enum LoginCard {
    static let width: CGFloat = 440
    static let maxHeight: CGFloat = 620
    static let outerPadding: CGFloat = .space24
}

struct LoginCardBackground: View {
    var body: some View {
        Color.accent.ignoresSafeArea()
    }
}

extension View {
    func loginCard() -> some View {
        frame(maxWidth: LoginCard.width, maxHeight: LoginCard.maxHeight)
            .clipShape(RoundedRectangle(cornerRadius: .radiusCard, style: .continuous))
            .elevation(.level16)
            .frame(maxWidth: .infinity)
            .padding(LoginCard.outerPadding)
    }
}

#if os(iOS)
    struct LoginCloseButton: View {
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                IconKit.close
                    .resizable()
                    .scaledToFit()
                    .bold()
                    .frame(width: .iconXSmall, height: .iconXSmall)
                    .foregroundStyle(Color.secondaryText)
                    .frame(width: .size36, height: .size36)
                    .background(Circle().fill(Color.macRow))
                    .frame(width: .size44, height: .size44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.Common.close)
        }
    }
#endif

#Preview("Lock card") {
    ZStack {
        LoginCardBackground()
        DSSheetSurface()
            .frame(height: .size96)
            .loginCard()
    }
}
