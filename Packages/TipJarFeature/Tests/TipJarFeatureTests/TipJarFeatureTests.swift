import ComposableArchitecture
import Localization
import StoreKit
import Testing
import TestUtils
@testable import TipJarFeature

@Suite(.isolatedDependencies)
@MainActor
struct TipJarFeatureTests {
    private let sample = [
        TipProduct(id: TipProductID.small, displayPrice: "$0.99"),
        TipProduct(id: TipProductID.medium, displayPrice: "$2.99"),
        TipProduct(id: TipProductID.large, displayPrice: "$4.99"),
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

    @Test("giving buys the picked amount, then says thank you and marks the supporter")
    func givingThanksTheSupporter() async {
        let bought = LockIsolated<String?>(nil)
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { id in
                bought.setValue(id)
                return .success
            }
        }
        await store.send(.amountSelected(TipProductID.small)) { $0.selectedID = TipProductID.small }
        await store.send(.giveButtonTapped) { $0.purchase = .purchasing(TipProductID.small) }
        await store.receive(\.purchaseResponse) {
            $0.purchase = .thanked
            $0.$isSupporter.withLock { $0 = true }
        }
        #expect(bought.value == TipProductID.small)
    }

    @Test("a cancelled tip clears the spinner and says no thank you")
    func tipNotCompleted() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { _ in .userCancelled }
        }

        await store.send(.giveButtonTapped) { $0.purchase = .purchasing(TipProductID.medium) }
        await store.receive(\.purchaseResponse) { $0.purchase = .idle }
    }

    @Test("A tip approved while the page still waits for it says thank you")
    func anApprovedTipIsThanked() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { _ in .pending }
        }

        await store.send(.giveButtonTapped) { $0.purchase = .purchasing(TipProductID.medium) }
        await store.receive(\.purchaseResponse) { $0.purchase = .pending }
        TipTransactionSettler.markSupporter(productID: TipProductID.medium, isRevoked: false)
        await store.receive(\.pendingTipSettled) {
            $0.purchase = .thanked
            $0.$isSupporter.withLock { $0 = true }
            $0.$settledTips.withLock { $0 = 1 }
        }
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
        await store.send(.giveButtonTapped) { $0.purchase = .purchasing(TipProductID.medium) }
        await store.receive(\.purchaseFailed) {
            $0.purchase = .failed(L10n.TipJar.errorPurchase)
        }
    }

    @Test("only one purchase runs at a time: a second tap while one is in flight is ignored")
    func singleInFlight() async {
        let store = TestStore(
            initialState: TipJarFeature.State(
                productsPhase: .loaded, products: sample, purchase: .purchasing(TipProductID.small)
            )
        ) {
            TipJarFeature()
        }
        await store.send(.giveButtonTapped)
    }

    @Test("a store that offers no amounts is a failure with Retry, not an empty page")
    func noProductsIsAFailure() async {
        let store = TestStore(initialState: TipJarFeature.State()) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.products = { [] }
        }
        await store.send(.task) { $0.productsPhase = .loading }
        await store.receive(\.productsFailed) { $0.productsPhase = .failed(L10n.TipJar.errorLoad) }
    }

    @Test("a cancel the store reports as an error is still a cancel")
    func aThrownCancelIsACancel() async {
        let store = TestStore(
            initialState: TipJarFeature.State(productsPhase: .loaded, products: sample)
        ) {
            TipJarFeature()
        } withDependencies: {
            $0.storeKitTipClient.purchase = { _ in throw StoreKitError.userCancelled }
        }
        await store.send(.giveButtonTapped) { $0.purchase = .purchasing(TipProductID.medium) }
        await store.receive(\.purchaseResponse) { $0.purchase = .idle }
    }
}
