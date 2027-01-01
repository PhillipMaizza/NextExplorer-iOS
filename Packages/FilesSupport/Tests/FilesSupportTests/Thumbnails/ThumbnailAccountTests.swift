import ComposableArchitecture
import DesignSystem
import FilesClient
@testable import FilesSupport
import Foundation
import SampleData
import Testing
import TestUtils

@Suite("Thumbnails of two signed in accounts")
struct ThumbnailAccountTests {
    private enum Constants {
        static let maxPixel: CGFloat = 64
        static let widths: [String: CGFloat] = [TestAccountID.alice: 8, TestAccountID.bob: 16]
    }

    private func picture(width: CGFloat) throws -> Data {
        let size = CGSize(width: width, height: width)
        let image = try #require(PlatformImageRenderer.image(size: size, opaque: true) { context in
            context.fill(CGRect(origin: .zero, size: size))
        })
        return try #require(image.jpegData(compressionQuality: 1))
    }

    private func request(_ path: String, signature: String, scope: String) -> ThumbnailRequest {
        ThumbnailRequest(
            serverURL: SampleServer.url, path: path, signature: signature, maxPixel: Constants.maxPixel,
            fileSize: nil, modified: nil, scope: scope
        )
    }

    private func state(
        _ request: ThumbnailRequest, activeAccount: String, data: @escaping @Sendable (URL) async throws -> Data
    ) async -> ThumbState? {
        await withDependencies {
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in nil }
            $0.filesClient.thumbnailURL = { _, _ in
                SampleServer.url.appendingPathComponent(request.signature)
            }
            $0.thumbnailCache = ThumbnailCache(
                data: data, resolvedURL: { _, _, resolve in try await resolve() }, clearMemory: {}
            )
        } operation: {
            await CacheAccountScope.withPinned(activeAccount) {
                var last: ThumbState?
                for await state in ThumbnailLoader.liveValue.states(request) {
                    last = state
                }
                return last
            }
        }
    }

    @Test("The same picture address shows each account its own picture")
    func picturesAreKeptPerAccount() async throws {
        let signature = TestID.name()
        let pictures = try Constants.widths.mapValues(picture)

        func shownWidth(for account: String) async -> CGFloat? {
            let shown = await state(
                request(TestPath.personalPhoto, signature: signature, scope: account), activeAccount: account
            ) { _ in pictures[CacheAccountScope.current] ?? Data() }
            return shown?.image?.cgImage.map { CGFloat($0.width) }
        }

        #expect(await shownWidth(for: TestAccountID.alice) == Constants.widths[TestAccountID.alice])
        #expect(await shownWidth(for: TestAccountID.bob) == Constants.widths[TestAccountID.bob])
    }

    @Test("The same text file path shows each account its own first lines")
    func snippetsAreKeptPerAccount() async {
        let signature = TestID.name()

        var seen: [String?] = []
        for account in [TestAccountID.alice, TestAccountID.bob] {
            let shown = await state(
                request(TestPath.personalNotes, signature: signature, scope: account), activeAccount: account
            ) { _ in Data(CacheAccountScope.current.utf8) }
            seen.append(shown?.snippet)
        }

        #expect(seen == [TestAccountID.alice, TestAccountID.bob].map { TextSnippet.make(from: Data($0.utf8)) })
    }

    @Test("A read that ends after the account changed is kept for neither account")
    func aLateReadIsNotKept() async {
        let signature = TestID.name()
        let late = request(TestPath.personalNotes, signature: signature, scope: TestAccountID.alice)

        _ = await state(late, activeAccount: TestAccountID.bob) { _ in Data(TestUser.bob.utf8) }
        let shown = await state(late, activeAccount: TestAccountID.alice) { _ in Data(TestUser.alice.utf8) }

        #expect(shown?.snippet == TestUser.alice)
    }
}
