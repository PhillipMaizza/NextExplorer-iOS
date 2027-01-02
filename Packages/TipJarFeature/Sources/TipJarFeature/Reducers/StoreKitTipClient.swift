import ComposableArchitecture
import CoreModels
import DependenciesMacros
import Foundation
import Localization
import StoreKit

/// The three consumable tip products. IDs must match the App Store Connect products and the
/// bundled `TipJar.storekit` config used on the simulator.
enum TipProductID {
    static let small = "\(prefix).small"
    static let medium = "\(prefix).medium"
    static let large = "\(prefix).large"
    static let all = [small, medium, large]
    /// Sold before 2.0; one still waiting for approval must be finished too.
    static let retired = ["\(prefix).coffee", "\(prefix).cake", "\(prefix).generous"]
    private static let prefix = "\(AppIdentity.bundleIdentifier).tip"
    static let featured = medium

    static func isTip(_ id: String) -> Bool {
        (all + retired).contains(id)
    }

    static func sizeName(for id: String) -> String {
        switch id {
        case small: L10n.TipJar.amountSmall
        case medium: L10n.TipJar.amountMedium
        default: L10n.TipJar.amountLarge
        }
    }
}

/// A tip tier resolved from StoreKit, price already localized by the store.
public struct TipProduct: Equatable, Identifiable, Sendable {
    public let id: String
    public let displayPrice: String
    var sizeName: String {
        TipProductID.sizeName(for: id)
    }

    public init(id: String, displayPrice: String) {
        self.id = id
        self.displayPrice = displayPrice
    }
}

public enum TipPurchaseOutcome: Equatable, Sendable {
    case success
    case userCancelled
    case pending
}

enum TipError: Error, Equatable {
    case productNotFound
    case unverified
}

@DependencyClient
struct StoreKitTipClient: Sendable {
    var products: @Sendable () async throws -> [TipProduct]
    var purchase: @Sendable (_ id: String) async throws -> TipPurchaseOutcome
}

extension StoreKitTipClient: DependencyKey {
    static let liveValue = StoreKitTipClient(
        products: {
            let storeProducts = try await Product.products(for: TipProductID.all)
            return storeProducts
                .sorted { $0.price < $1.price }
                .map { TipProduct(id: $0.id, displayPrice: $0.displayPrice) }
        },
        purchase: { id in
            guard let product = try await Product.products(for: [id]).first else {
                throw TipError.productNotFound
            }
            switch try await product.purchase() {
            case let .success(verification):
                // Consumable: nothing to unlock, so finish right away, verified or not, so an
                // unverified transaction is not redelivered on every launch.
                guard await TipTransactionSettler.settle(verification) else { throw TipError.unverified }
                TipTransactionSettler.markSupporter(productID: id, isRevoked: false)
                return .success
            case .userCancelled:
                return .userCancelled
            case .pending:
                return .pending
            @unknown default:
                return .pending
            }
        }
    )

    static let testValue = StoreKitTipClient()

    static let previewValue = StoreKitTipClient(
        products: {
            [
                TipProduct(id: TipProductID.small, displayPrice: "$0.99"),
                TipProduct(id: TipProductID.medium, displayPrice: "$2.99"),
                TipProduct(id: TipProductID.large, displayPrice: "$4.99"),
            ]
        },
        purchase: { _ in .success }
    )
}

extension DependencyValues {
    var storeKitTipClient: StoreKitTipClient {
        get { self[StoreKitTipClient.self] }
        set { self[StoreKitTipClient.self] = newValue }
    }
}
