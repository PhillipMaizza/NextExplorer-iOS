import ComposableArchitecture
@testable import FilesTransfers
import Foundation
import Testing
import TestUtils

extension DownloadQueueFeatureTests {
    @Test("Leaving the account discards every staged device save")
    func leavingTheAccountDiscardsTheStagedFiles() async {
        let discards = LockIsolated(0)
        let store = makeStore {
            $0.deviceSaver = DeviceSaver(
                saveToPhotos: { _, _ in },
                stage: { _, name in URL(fileURLWithPath: "/staged/\(name)") },
                discard: { _ in },
                discardAll: { discards.withValue { $0 += 1 } }
            )
        }

        await store.send(.accountLeft).finish()

        #expect(discards.value == 1)
    }
}
