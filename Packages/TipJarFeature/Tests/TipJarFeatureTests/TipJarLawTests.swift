import ComposableArchitecture
import Foundation
import Localization
import ReducerLaws
import Testing
import TestUtils
@testable import TipJarFeature

@Suite(.isolatedDependencies)
@MainActor
struct TipJarLawTests {
    private nonisolated static let product = TipProduct(id: TipProductID.featured, displayPrice: "")

    @Test(arguments: [
        ReloadLaw<TipJarFeature>(
            \.productsFailed,
            state: TipJarFeature.State(),
            load: .task,
            retry: .retryButtonTapped,
            shows: L10n.TipJar.errorLoad
        ) { values, held in
            values.storeKitTipClient.products = {
                try await held()
                return [product]
            }
        },
    ])
    func loading(_ law: ReloadLaw<TipJarFeature>) async {
        await law.check(TipJarFeature(), failure: TipError.productNotFound)
    }

    @Test(arguments: [
        ChangeLaw<TipJarFeature>(
            \.purchaseFailed,
            state: TipJarFeature.State(productsPhase: .loaded, products: [product]),
            path: [.giveButtonTapped],
            shows: L10n.TipJar.errorPurchase
        ) { values, held in
            values.storeKitTipClient.purchase = { _ in
                try await held()
                return .success
            }
        },
    ])
    func giving(_ law: ChangeLaw<TipJarFeature>) async {
        await law.check(TipJarFeature(), failure: TipError.productNotFound)
    }
}
