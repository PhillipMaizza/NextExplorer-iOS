import DesignSystem
import Localization
import SwiftUI

enum LoginCard {
    static let width: CGFloat = 440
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
