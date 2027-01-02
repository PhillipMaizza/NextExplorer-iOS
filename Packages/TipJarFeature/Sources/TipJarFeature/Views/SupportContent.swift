import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct SupportContent: View {
    let store: StoreOf<TipJarFeature>
    let reportURL: URL

    var body: some View {
        VStack(alignment: .leading, spacing: .space16) {
            Text(L10n.TipJar.explanation)
                .type(.body2(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)
            if case let .failed(error) = store.purchase {
                DSNote(error, kind: .error)
            }
            if store.purchase == .pending {
                DSNote(L10n.TipJar.pending, kind: .info)
            }
            amounts
                .announcesError(store.purchase == .pending ? L10n.TipJar.pending : nil)
            SupportWays(reportURL: reportURL)
        }
    }

    @ViewBuilder
    private var amounts: some View {
        switch store.productsPhase {
        case .idle, .loading:
            VStack(spacing: .space16) {
                SupportAmounts(products: TipProduct.placeholders, selectedID: nil) { _ in }
                giveButton(price: TipProduct.placeholderPrice).glowing()
            }
            .redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        case let .failed(message, _):
            DSNote(message, kind: .error, actionTitle: L10n.Common.retry) { store.send(.retryButtonTapped) }
                .accessibilityElement(children: .contain)
        case .loaded:
            SupportAmounts(products: store.products, selectedID: store.selectedProduct?.id) {
                store.send(.amountSelected($0))
            }
            .allowsHitTesting(store.purchasingID == nil)
            if let product = store.selectedProduct {
                giveButton(price: product.displayPrice)
            }
        }
    }

    private func giveButton(price: String) -> some View {
        Button(L10n.TipJar.give(price)) { store.send(.giveButtonTapped) }
            .buttonStyle(.ds(.primary, width: .full, isLoading: store.purchasingID != nil))
            .disabled(store.purchasingID != nil)
    }
}

extension TipProduct {
    static let placeholderPrice = "MMMM"
    static let placeholders = TipProductID.all.map { TipProduct(id: $0, displayPrice: placeholderPrice) }
}

enum PreviewTips {
    static let products = [
        TipProduct(id: TipProductID.small, displayPrice: "$0.99"),
        TipProduct(id: TipProductID.medium, displayPrice: "$2.99"),
        TipProduct(id: TipProductID.large, displayPrice: "$4.99"),
    ]

    @MainActor
    static func store(
        phase: DataPhase = .loaded,
        purchase: TipJarFeature.Purchase = .idle
    ) -> StoreOf<TipJarFeature> {
        Store(initialState: TipJarFeature.State(
            productsPhase: phase, products: phase == .loaded ? products : [], purchase: purchase
        )) { EmptyReducer() }
    }
}

#Preview("Loaded") {
    SupportContent(store: PreviewTips.store(), reportURL: URL(fileURLWithPath: "/")).padding()
}

#Preview("Loading") {
    SupportContent(store: PreviewTips.store(phase: .loading), reportURL: URL(fileURLWithPath: "/")).padding()
}
