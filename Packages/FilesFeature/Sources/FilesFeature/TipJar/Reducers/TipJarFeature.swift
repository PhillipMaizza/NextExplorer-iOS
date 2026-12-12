import ComposableArchitecture
import CoreModels
import Foundation
import Localization

/// The "buy me a coffee" tip jar. Loads three consumable tiers from StoreKit, buys the tapped
/// one, and shows a short thank you. Purely a gift: nothing is unlocked, so a consumable is
/// finished the moment it completes (see `StoreKitTipClient`).
@Reducer
public struct TipJarFeature {
    public enum Purchase: Equatable, Sendable {
        case idle
        /// The tier whose purchase is in flight, so only its price swaps to a spinner.
        case purchasing(String)
        case failed(String)
        /// A neutral note (not an error): shown when a purchase is deferred for approval
        /// (Ask to Buy), so the user isn't left with a spinner that silently vanishes.
        case pending
    }

    @ObservableState
    public struct State: Equatable {
        public var productsPhase: DataPhase
        public var products: [TipProduct]
        public var purchase: Purchase

        var purchasingID: String? {
            if case let .purchasing(id) = purchase {
                id
            } else {
                nil
            }
        }

        public init(productsPhase: DataPhase = .idle, products: [TipProduct] = [], purchase: Purchase = .idle) {
            self.productsPhase = productsPhase
            self.products = products
            self.purchase = purchase
        }
    }

    public enum Action: Sendable {
        case task
        case retryButtonTapped
        case productsResponse([TipProduct])
        case productsFailed(String)
        case tipButtonTapped(String)
        case purchaseResponse(TipPurchaseOutcome)
        case purchaseFailed(String)
        case delegate(Delegate)

        public enum Delegate: Sendable {
            /// A tip completed. The parent dismisses the sheet and shows the thank you toast.
            case tipped
        }
    }

    @Dependency(\.storeKitTipClient) var client

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task, .retryButtonTapped:
                guard state.productsPhase.shouldLoadOnAppear else { return .none }
                state.productsPhase = .loading
                let client = client
                return .run { send in
                    do {
                        try await send(.productsResponse(client.products()))
                    } catch {
                        await send(.productsFailed(L10n.TipJar.errorLoad))
                    }
                }

            case let .productsResponse(products):
                state.products = products
                state.productsPhase = .loaded
                return .none

            case let .productsFailed(message):
                state.productsPhase = .failed(message)
                return .none

            case let .tipButtonTapped(id):
                guard state.purchasingID == nil else { return .none }
                state.purchase = .purchasing(id)
                let client = client
                return .run { send in
                    do {
                        try await send(.purchaseResponse(client.purchase(id)))
                    } catch {
                        await send(.purchaseFailed(L10n.TipJar.errorPurchase))
                    }
                }

            case let .purchaseResponse(outcome):
                state.purchase = outcome == .pending ? .pending : .idle
                return outcome == .success ? .send(.delegate(.tipped)) : .none

            case let .purchaseFailed(message):
                state.purchase = .failed(message)
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
