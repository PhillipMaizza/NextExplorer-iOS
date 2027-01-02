import AppStorageKeys
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import StoreKit

/// "Support the project": loads three consumable tiers from StoreKit, buys the picked one, then
/// says thank you and marks this device as a supporter. Purely a gift: nothing is unlocked, so a consumable is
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
        case thanked
    }

    @ObservableState
    public struct State: Equatable {
        var productsPhase: DataPhase
        var products: [TipProduct]
        var purchase: Purchase
        var selectedID = TipProductID.featured
        @Shared(.appStorage(AppStorageKeys.isSupporter)) var isSupporter = false
        @Shared(.settledTips) var settledTips

        var selectedProduct: TipProduct? {
            products.first { $0.id == selectedID } ?? products.first
        }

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
        case amountSelected(String)
        case giveButtonTapped
        case purchaseResponse(TipPurchaseOutcome)
        case purchaseFailed(String)
        case pendingTipSettled
    }

    private enum CancelID { case pending }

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
                    if let products = try? await client.products(), !products.isEmpty {
                        await send(.productsResponse(products))
                    } else {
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

            case let .amountSelected(id):
                guard state.purchasingID == nil else { return .none }
                state.selectedID = id
                return .none

            case .giveButtonTapped:
                guard state.purchasingID == nil, let id = state.selectedProduct?.id else { return .none }
                state.purchase = .purchasing(id)
                let client = client
                return .concatenate(.cancel(id: CancelID.pending), .run { send in
                    do {
                        try await send(.purchaseResponse(client.purchase(id)))
                    } catch StoreKitError.userCancelled {
                        await send(.purchaseResponse(.userCancelled))
                    } catch {
                        await send(.purchaseFailed(L10n.TipJar.errorPurchase))
                    }
                })

            case let .purchaseResponse(outcome):
                switch outcome {
                case .success:
                    state.purchase = .thanked
                    state.$isSupporter.withLock { $0 = true }
                case .pending:
                    state.purchase = .pending
                    return .publisher { [settled = state.$settledTips] in
                        settled.publisher.dropFirst().map { _ in .pendingTipSettled }
                    }
                    .cancellable(id: CancelID.pending, cancelInFlight: true)
                case .userCancelled: state.purchase = .idle
                }
                return .none

            case .pendingTipSettled:
                state.purchase = .thanked
                return .cancel(id: CancelID.pending)

            case let .purchaseFailed(message):
                state.purchase = .failed(message)
                return .none
            }
        }
    }
}
