import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesFeature
@testable import FilesSupport
import Foundation
import SampleData
import Testing
import TestUtils

@Suite("Thumbnail loader", .serialized)
struct ThumbnailLoaderTests {
    private enum Constants {
        static let maxPixel: CGFloat = 64
        static let askedDelay = Duration.seconds(3)
    }

    private func request(path: String) -> ThumbnailRequest {
        ThumbnailRequest(
            serverURL: SampleServer.url, path: path, signature: TestID.name(), maxPixel: Constants.maxPixel,
            fileSize: nil, modified: nil
        )
    }

    private func states(_ request: ThumbnailRequest) async -> [ThumbState] {
        var all: [ThumbState] = []
        for await state in ThumbnailLoader.liveValue.states(request) {
            all.append(state)
        }
        return all
    }

    @Test
    func aFileTheServerMadeNoThumbnailOfEndsEmpty() async {
        let result = await withDependencies {
            $0.filesClient.thumbnailURL = { _, _ in nil }
            $0.thumbnailCache = .testValue
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in nil }
        } operation: {
            await states(request(path: "Docs/\(TestID.name()).bin"))
        }
        #expect(result.count == 1)
        #expect(result.first?.isEmpty == true)
    }

    @Test
    func aThumbnailBeingMadeIsAskedForAgainAfterTheDelayTheServerGave() async {
        let clock = TestClock()
        let asks = LockIsolated(0)
        let task = Task {
            await withDependencies {
                $0.continuousClock = clock
                $0.thumbnailCache = .testValue
                $0.offlineFileStore.localURLIgnoringStaleness = { _ in nil }
                $0.filesClient.thumbnailURL = { _, _ in
                    let attempt = asks.withValue { value -> Int in
                        value += 1
                        return value
                    }
                    if attempt == 1 {
                        throw ThumbnailPendingError(retryAfter: Constants.askedDelay)
                    }
                    return nil
                }
            } operation: {
                await states(request(path: "Docs/\(TestID.name()).bin"))
            }
        }
        await clock.advance(by: .seconds(1))
        #expect(asks.value == 1)
        await clock.advance(by: Constants.askedDelay)
        let result = await task.value
        #expect(asks.value == 2)
        #expect(result.first?.isEmpty == true)
    }
}
