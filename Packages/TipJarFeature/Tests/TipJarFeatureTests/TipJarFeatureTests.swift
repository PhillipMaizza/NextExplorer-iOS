import ComposableArchitecture
import Localization
import Testing
import TestUtils
@testable import TipJarFeature

@Suite(.isolatedDependencies)
@MainActor
struct TipJarFeatureTests {
    private let sample = [
        TipProduct(id: TipProductID.coffee, displayName: "Coffee", displayPrice: "$0.99"),
        TipProduct(id: TipProductID.cake, displayName: "Cake", displayPrice: "$2.99"),
        TipProduct(id: TipProductID.generous, displayName: "Generous", displayPrice: "$4.99"),
    ]

    @Test("products load: task moves to loading then loaded with the sorted tiers")
    func loadSuccess() async {
        let store = TestStore(initialState: TipJarFeature.State()) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.products = { [sample] in sample }
        }
        await store.send(.task) { $0.productsPhase = .loading }
        await store.receive(\.productsResponse) {
            $0.products = sample
            $0.productsPhase = .loaded
        }
    }

    @Test("products load failure: task lands on a failed phase with the localized message")
    func loadFailure() async {
        let store = TestStore(initialState: TipJarFeature.State()) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.products = { throw TipError.productNotFound }
        }
        await store.send(.task) { $0.productsPhase = .loading }
        await store.receive(\.productsFailed) {
            $0.productsPhase = .failed(L10n.TipJar.errorLoad)
        }
    }

    @Test("retry after a failed load fetches the products again")
    func retryAfterFailure() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .failed(L10n.TipJar.errorLoad))
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.products = { [sample] in sample }
        }
        await store.send(.retryButtonTapped) { $0.productsPhase = .loading }
        await store.receive(\.productsResponse) {
            $0.products = sample
            $0.productsPhase = .loaded
        }
    }

    @Test("a second task while already loaded does not refetch")
    func noRefetchWhenLoaded() async {
        let store = TestStore(initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)) {
            TipJarFeature()
        }
        await store.send(.task)
    }

    @Test("tip success: the tapped tier shows a spinner, then delegates .tipped")
    func tipSuccess() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { _ in .success }
        }
        await store.send(.tipButtonTapped(TipProductID.coffee)) { $0.purchase = .purchasing(TipProductID.coffee) }
        await store.receive(\.purchaseResponse) { $0.purchase = .idle }
        await store.receive(\.delegate)
    }

    @Test("tip cancelled: clears the spinner and does not delegate")
    func tipCancelled() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { _ in .userCancelled }
        }
        await store.send(.tipButtonTapped(TipProductID.cake)) { $0.purchase = .purchasing(TipProductID.cake) }
        await store.receive(\.purchaseResponse) { $0.purchase = .idle }
    }

    @Test("tip failure: surfaces the localized error and clears the spinner")
    func tipFailure() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { _ in throw TipError.unverified }
        }
        await store.send(.tipButtonTapped(TipProductID.generous)) { $0.purchase = .purchasing(TipProductID.generous) }
        await store.receive(\.purchaseFailed) {
            $0.purchase = .failed(L10n.TipJar.errorPurchase)
        }
    }

    @Test("tip pending: shows the neutral waiting note, clears the spinner, does not delegate")
    func tipPending() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { _ in .pending }
        }
        await store.send(.tipButtonTapped(TipProductID.coffee)) { $0.purchase = .purchasing(TipProductID.coffee) }
        await store.receive(\.purchaseResponse) {
            $0.purchase = .pending
        }
    }

    @Test("only one purchase runs at a time: a second tap while one is in flight is ignored")
    func singleInFlight() async {
        let store = TestStore(
            initialState: TipJarFeature.State(
                productsPhase: .loaded, products: sample, purchase: .purchasing(TipProductID.coffee)
            )
        ) {
            TipJarFeature()
        }
        await store.send(.tipButtonTapped(TipProductID.cake))
    }
}
