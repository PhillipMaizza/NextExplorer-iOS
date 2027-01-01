import Foundation
import StoreKit

/// App lifetime observer that finishes tip transactions delivered outside the inline
/// `purchase()` call. Ask to Buy approvals, and purchases interrupted then completed on a later
/// launch, arrive only through `Transaction.updates`. Left undrained, StoreKit redelivers the
/// same transaction on every launch. Tips are consumables that unlock nothing, so every tip
/// transaction is finished, an unverified one after being logged.
///
/// Start it once, as early as possible, from the app's root view `.task` so a transaction that
/// resolves while the app is backgrounded is settled the moment it returns.
public enum TipTransactionObserver {
    public static func run() async {
        async let restored: Void = restoreSupporter()
        for await update in Transaction.updates {
            await TipTransactionSettler.settleIfTip(update)
        }
        await restored
    }

    private static func restoreSupporter() async {
        for await case let .verified(transaction) in Transaction.all {
            TipTransactionSettler.markSupporter(
                productID: transaction.productID, isRevoked: transaction.revocationDate != nil
            )
        }
    }
}
