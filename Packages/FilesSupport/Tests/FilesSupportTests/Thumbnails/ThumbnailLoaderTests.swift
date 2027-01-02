import ComposableArchitecture
import CoreGraphics
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesSupport
import Foundation
import SampleData
import ShareUploads
import Testing
import TestUtils

@Suite("Thumbnail loader", .serialized)
struct ThumbnailLoaderTests {
    private enum Constants {
        static let maxPixel: CGFloat = 64
        static let largePixel: CGFloat = 256
        static let askedDelay = Duration.seconds(3)
    }

    private func request(path: String, maxPixel: CGFloat = Constants.maxPixel) -> ThumbnailRequest {
        ThumbnailRequest(
            serverURL: SampleServer.url, path: path, signature: TestID.name(), maxPixel: maxPixel,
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
            await states(request(path: "\(TestFolder.docs)/\(TestID.name()).bin"))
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
                await states(request(path: "\(TestFolder.docs)/\(TestID.name()).bin"))
            }
        }
        await clock.advance(by: .seconds(1))
        #expect(asks.value == 1)
        await clock.advance(by: Constants.askedDelay)
        let result = await task.value
        #expect(asks.value == 2)
        #expect(result.first?.isEmpty == true)
    }

    private func jpeg(side: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let image = try #require(context.makeImage())
        return try #require(ThumbnailRendering.jpegData(image, quality: 1))
    }

    @Test("A picture first shown small is decoded again for a bigger place instead of being stretched")
    func aBiggerPlaceGetsItsOwnDecode() async throws {
        let data = try jpeg(side: Int(Constants.largePixel))
        let url = SampleServer.url.appendingPathComponent(TestID.name())
        let path = "\(TestFolder.docs)/\(TestFile.photo)"
        let cache = ThumbnailCache(data: { _ in data }, resolvedURL: { _, _, _ in url }, clearMemory: {})
        let widths = await withDependencies {
            $0.thumbnailCache = cache
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in nil }
        } operation: {
            var widths: [Int?] = []
            for side in [Constants.maxPixel, Constants.largePixel] {
                guard case let .image(image)? = await states(request(path: path, maxPixel: side)).last else { continue }
                widths.append(image.cgImage?.width)
            }
            return widths
        }
        #expect(widths == [64, 256])
    }
}
