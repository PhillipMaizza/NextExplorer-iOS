import AppStorageKeys
import ComposableArchitecture
import Foundation
import Testing
import TestUtils
@testable import TipJarFeature

@Suite(.isolatedDependencies)
struct TipTransactionSettlerTests {
    private struct VerificationFailure: Error {}

    private final class FakeTransaction: TipSettleable {
        let productID: String
        let revocationDate: Date?
        private let finishCount = LockIsolated(0)

        init(productID: String, revocationDate: Date? = nil) {
            self.productID = productID
            self.revocationDate = revocationDate
        }

        var finishes: Int {
            finishCount.value
        }

        func finish() async {
            finishCount.withValue { $0 += 1 }
        }
    }

    @Test(
        "a tip transaction is always finished, so it is not redelivered, and reports whether it verified",
        arguments: [
            (nil as (any Error)?, true),
            (VerificationFailure() as any Error, false),
        ]
    )
    func settlingFinishes(error: (any Error)?, expected: Bool) async {
        let transaction = FakeTransaction(productID: TipProductID.small)

        let isVerified = await TipTransactionSettler.settle(transaction, verificationError: error)

        #expect(isVerified == expected)
        #expect(transaction.finishes == 1)
    }

    @Test(arguments: TipProductID.all + TipProductID.retired)
    func theObserverFinishesVerifiedAndUnverifiedUpdatesForEveryTipProduct(productID: String) async {
        let verified = FakeTransaction(productID: productID)
        let unverified = FakeTransaction(productID: productID)

        await TipTransactionSettler.settleIfTip(verified, verificationError: nil)
        await TipTransactionSettler.settleIfTip(unverified, verificationError: VerificationFailure())

        #expect(verified.finishes == 1)
        #expect(unverified.finishes == 1)
    }

    @Test
    func theObserverLeavesTransactionsForOtherProductsAlone() async {
        let other = FakeTransaction(productID: "com.example.other")

        await TipTransactionSettler.settleIfTip(other, verificationError: nil)
        await TipTransactionSettler.settleIfTip(other, verificationError: VerificationFailure())

        #expect(other.finishes == 0)
    }

    @Test("a tip approved later marks the supporter, one that fails verification does not", arguments: [
        (nil as (any Error)?, true),
        (VerificationFailure() as any Error, false),
    ])
    func aLaterTipMarksTheSupporter(error: (any Error)?, expected: Bool) async {
        await TipTransactionSettler.settleIfTip(
            FakeTransaction(productID: TipProductID.small), verificationError: error
        )

        @Shared(.appStorage(AppStorageKeys.isSupporter)) var isSupporter = false
        #expect(isSupporter == expected)
    }

    @Test("a tip in the purchase history brings the mark back, a refunded one or another product does not", arguments: [
        (TipProductID.large, false, true),
        (TipProductID.retired[0], false, true),
        (TipProductID.large, true, false),
        ("com.example.other", false, false),
    ])
    func theHistoryBringsTheMarkBack(productID: String, isRevoked: Bool, expected: Bool) {
        TipTransactionSettler.markSupporter(productID: productID, isRevoked: isRevoked)

        @Shared(.appStorage(AppStorageKeys.isSupporter)) var isSupporter = false
        #expect(isSupporter == expected)
    }

    @Test("a refund that arrives later does not make a supporter, and is still finished")
    func aRefundDoesNotMarkTheSupporter() async {
        let refunded = FakeTransaction(productID: TipProductID.small, revocationDate: MockDate.date)

        await TipTransactionSettler.settleIfTip(refunded, verificationError: nil)

        @Shared(.appStorage(AppStorageKeys.isSupporter)) var isSupporter = false
        #expect(!isSupporter)
        #expect(refunded.finishes == 1)
    }
}
