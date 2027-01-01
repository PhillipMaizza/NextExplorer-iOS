import DesignSystem
import Localization
import SwiftUI

struct TwoFactorStepTitle: View {
    private let number: Int
    private let title: String

    init(_ number: Int, _ title: String) {
        self.number = number
        self.title = title
    }

    var body: some View {
        HStack(spacing: .space8) {
            Text(number, format: .number)
                .type(.body3(.semibold), style: .custom(.accentText))
                .frame(width: .size24, height: .size24)
                .background(Circle().fill(Color.accent.opacity(.opacityWash)))
            Text(title).type(.body1(.semibold), style: .primaryOnSurface)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Steps") {
    VStack(alignment: .leading, spacing: .space16) {
        TwoFactorStepTitle(1, L10n.TwoFactor.stepAddKey)
        TwoFactorStepTitle(2, L10n.TwoFactor.stepEnterCode)
    }
    .padding()
}
