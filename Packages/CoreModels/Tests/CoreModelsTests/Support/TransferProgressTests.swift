@testable import CoreModels
import Testing

struct TransferProgressTests {
    @Test("TransferProgress derives a fraction only when the total is known")
    func transferProgressFraction() {
        #expect(TransferProgress(receivedBytes: 50, expectedBytes: 200).fraction == 0.25)
        #expect(TransferProgress(receivedBytes: 50, expectedBytes: nil).fraction == nil)
        #expect(TransferProgress(receivedBytes: 200, expectedBytes: 200).isComplete)
        #expect(!TransferProgress(receivedBytes: 200, expectedBytes: nil).isComplete)
    }
}
