import AppStorageKeys
import ComposableArchitecture
import CoreModels
import Foundation
import os
import StoreKit

/// The slice of a StoreKit transaction the tip flow needs, so settling can be tested with a fake
/// (a real `Transaction` cannot be constructed outside StoreKit).
protocol TipSettleable: Sendable {
    var productID: String { get }
    var revocationDate: Date? { get }
    func finish() async
}

extension Transaction: TipSettleable {}

extension SharedKey where Self == InMemoryKey<Int>.Default {
    static var settledTips: Self {
        Self[.inMemory("settledTips"), default: 0]
    }
}

/// Finishes tip transactions, verified or not. A tip is a consumable that unlocks nothing, so a
/// transaction that failed JWS verification grants nothing either way; it is logged and then
/// finished so StoreKit stops redelivering it on every launch.
enum TipTransactionSettler {
    private enum Constants {
        static let subsystem = AppIdentity.bundleIdentifier
        static let category = "TipJar"
    }

    private static let logger = Logger(subsystem: Constants.subsystem, category: Constants.category)

    /// Returns whether the transaction was verified.
    @discardableResult
    static func settle(_ result: VerificationResult<Transaction>) async -> Bool {
        let (transaction, error) = result.transactionAndError
        return await settle(transaction, verificationError: error)
    }

    @discardableResult
    static func settle(_ transaction: some TipSettleable, verificationError: (any Error)?) async -> Bool {
        if let verificationError {
            logger.error(
                "Finishing unverified tip transaction for \(transaction.productID, privacy: .public): \(String(describing: verificationError), privacy: .public)"
            )
        }
        await transaction.finish()
        return verificationError == nil
    }

    /// Settles only transactions for the tip products; anything else is left for its owner.
    static func settleIfTip(_ transaction: some TipSettleable, verificationError: (any Error)?) async {
        guard TipProductID.isTip(transaction.productID),
              await settle(transaction, verificationError: verificationError)
        else { return }
        markSupporter(productID: transaction.productID, isRevoked: transaction.revocationDate != nil)
    }

    static func markSupporter(productID: String, isRevoked: Bool) {
        guard TipProductID.isTip(productID), !isRevoked else { return }
        @Shared(.appStorage(AppStorageKeys.isSupporter)) var isSupporter = false
        $isSupporter.withLock { $0 = true }
        @Shared(.settledTips) var settledTips
        $settledTips.withLock { $0 += 1 }
    }

    static func settleIfTip(_ result: VerificationResult<Transaction>) async {
        let (transaction, error) = result.transactionAndError
        await settleIfTip(transaction, verificationError: error)
    }
}

private extension VerificationResult<Transaction> {
    var transactionAndError: (Transaction, (any Error)?) {
        switch self {
        case let .verified(transaction): (transaction, nil)
        case let .unverified(transaction, error): (transaction, error)
        }
    }
}
