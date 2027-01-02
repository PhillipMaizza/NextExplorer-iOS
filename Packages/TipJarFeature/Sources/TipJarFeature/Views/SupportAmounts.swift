import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let minimumScale: CGFloat = 0.7
}

struct SupportAmounts: View {
    let products: [TipProduct]
    let selectedID: String?
    let onSelect: (String) -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: .space12))
            : AnyLayout(HStackLayout(spacing: .space12))
        layout {
            ForEach(products) { product in
                Button { onSelect(product.id) } label: { tile(product) }
                    .buttonStyle(DSPressableButtonStyle())
                    .accessibilityLabel(L10n.Common.pair(product.sizeName, product.displayPrice))
                    .accessibilityAddTraits(product.id == selectedID ? .isSelected : [])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tile(_ product: TipProduct) -> some View {
        VStack(spacing: .space4) {
            Text(product.displayPrice)
                .type(.headline4, style: .primaryOnSurface)
                .lineLimit(1)
                .minimumScaleFactor(Constants.minimumScale)
            Text(product.sizeName).type(.body3(.regular), style: .secondary)
        }
        .padding(.vertical, .space16)
        .padding(.horizontal, .space8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isRegularLayout ? Color.regularRow : Color.backgroundSecondary, in: shape)
        .overlay(shape.strokeBorder(Color.accent, lineWidth: .borderWidthFocused).opacity(
            product.id == selectedID
                ? 1
                : 0
        ))
        .animation(DSMotion.quickFade, value: selectedID)
        .contentShape(shape)
    }
}

#Preview {
    SupportAmounts(products: PreviewTips.products, selectedID: TipProductID.medium) { _ in }
        .padding()
}
