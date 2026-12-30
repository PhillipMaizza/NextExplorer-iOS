import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let contentSpacing: CGFloat = .space24
    static let rowSpacing: CGFloat = .space12
    static let horizontalPadding: CGFloat = .space24
    static let verticalPadding: CGFloat = .space24
    static let rowVerticalPadding: CGFloat = .space16
    static let rowHorizontalPadding: CGFloat = .space16
    static let emojiToTitle: CGFloat = .space12
    static let maxHeightFraction: CGFloat = 0.7
}

/// "Buy me a coffee" tip jar: a short note and three consumable tiers, each row `emoji · title
/// : price`, the tapped row's price swapping to a spinner while StoreKit runs. A gift, nothing
/// is unlocked.
struct TipJarSheet: View {
    @Bindable var store: StoreOf<TipJarFeature>
    let onClose: () -> Void

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: Metrics.maxHeightFraction) {
            VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                DSSheetHeader(
                    icon: IconKit.logo,
                    title: L10n.TipJar.title,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onClose
                )

                Text(L10n.TipJar.explanation)
                    .type(.body2(.regular), style: .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if case let .failed(error) = store.purchase {
                    DSNote(error, kind: .error)
                }

                if store.purchase == .pending {
                    DSNote(L10n.TipJar.pending, kind: .info)
                }

                content
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.verticalPadding)
        } footer: {
            EmptyView()
        }
        .background(Color.backgroundPrimary.ignoresSafeArea())
        .task { store.send(.task) }
    }

    @ViewBuilder
    private var content: some View {
        switch store.productsPhase {
        case .idle, .loading:
            tierCard(TipProduct.placeholders).tipJarSkeleton()
        case let .failed(message, _):
            DSNote(message, kind: .error)
            Button(L10n.Common.retry) { store.send(.retryButtonTapped) }
                .buttonStyle(.ds(.secondary, width: .full))
        case .loaded:
            tierCard(Array(store.products))
        }
    }

    private func tierCard(_ products: [TipProduct]) -> some View {
        VStack(spacing: .zero) {
            ForEach(products) { product in
                if product.id != products.first?.id {
                    Divider()
                }
                tierRow(product)
            }
        }
        .padding(.horizontal, Metrics.rowHorizontalPadding)
        .dsCard(padding: .zero)
    }

    private func tierRow(_ product: TipProduct) -> some View {
        Button {
            store.send(.tipButtonTapped(product.id))
        } label: {
            HStack(spacing: Metrics.emojiToTitle) {
                Text(product.emoji).type(.body1(.regular))
                Text(product.displayName).type(.body2(.semibold), style: .primaryOnSurface)
                Spacer(minLength: Metrics.rowSpacing)
                if store.purchasingID == product.id {
                    DSSpinner(size: .small)
                } else {
                    Text(product.displayPrice).type(.body2(.semibold), style: .secondary)
                }
            }
            .padding(.vertical, Metrics.rowVerticalPadding)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .disabled(store.purchasingID != nil && store.purchasingID != product.id)
        .allowsHitTesting(store.purchasingID == nil)
        .accessibilityLabel(L10n.Common.pair(product.displayName, product.displayPrice))
        .accessibilityValue(store.purchasingID == product.id ? L10n.Common.loading : "")
    }
}

extension TipProduct {
    static let placeholders = TipProductID.all.map {
        TipProduct(id: $0, displayName: L10n.TipJar.title, displayPrice: "MMMM")
    }
}

extension View {
    func tipJarSkeleton() -> some View {
        redacted(reason: .placeholder)
            .glowing()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

@MainActor
private func tipJarPreview(_ mutate: @Sendable (inout TipJarFeature.State) -> Void = { _ in }) -> some View {
    var state = TipJarFeature.State()
    mutate(&state)
    return Color.clear.sheet(isPresented: .constant(true)) {
        TipJarSheet(
            store: Store(initialState: state) { TipJarFeature() } withDependencies: {
                $0.storeKitTipClient = .previewValue
            },
            onClose: {}
        )
    }
}

enum PreviewTips {
    static let products = [
        TipProduct(id: TipProductID.coffee, displayName: "Coffee", displayPrice: "$0.99"),
        TipProduct(id: TipProductID.cake, displayName: "Cake", displayPrice: "$2.99"),
        TipProduct(id: TipProductID.generous, displayName: "Generous", displayPrice: "$4.99"),
    ]
}

#Preview("Loading") { tipJarPreview { $0.productsPhase = .loading } }

#Preview("Loaded") {
    tipJarPreview {
        $0.productsPhase = .loaded
        $0.products = PreviewTips.products
    }
}

#Preview("Purchasing") {
    tipJarPreview {
        $0.productsPhase = .loaded
        $0.products = PreviewTips.products
        $0.purchase = .purchasing(TipProductID.cake)
    }
}

#Preview("Error") {
    tipJarPreview {
        $0.productsPhase = .loaded
        $0.products = PreviewTips.products
        $0.purchase = .failed("Purchase failed. Please try again.")
    }
}

#Preview("Failed load") { tipJarPreview { $0.productsPhase = .failed("Couldn't load tips.") } }
