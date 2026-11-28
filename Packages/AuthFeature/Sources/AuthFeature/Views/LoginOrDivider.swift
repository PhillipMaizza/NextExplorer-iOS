import DesignSystem
import Localization
import SwiftUI

struct LoginOrDivider: View {
    var body: some View {
        HStack(spacing: .space12) {
            line
            Text(L10n.Login.orDivider)
                .type(.body2(.semibold), style: .secondary)
                .fixedSize()
            line
        }
        .accessibilityHidden(true)
    }

    private var line: some View {
        Rectangle()
            .fill(Color.secondaryText.opacity(.opacityDim))
            .frame(height: .borderWidthHairline)
    }
}

#Preview {
    LoginOrDivider()
        .padding(.space24)
}
