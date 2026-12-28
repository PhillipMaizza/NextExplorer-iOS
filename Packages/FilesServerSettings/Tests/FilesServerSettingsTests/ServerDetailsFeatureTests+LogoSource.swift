import ComposableArchitecture
import DesignSystem
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

private enum Constants {
    static let maxSourceBytes = 64 * 1024 * 1024
}

extension ServerDetailsFeatureTests {
    private func chosenFileStore(_ bytes: Data) throws -> (TestStoreOf<ServerDetailsFeature>, URL) {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(TestID.name()).png")
        try bytes.write(to: file)
        let store = TestStore(initialState: makeState()) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.pickedFile = .liveValue
        }
        return (store, file)
    }

    @Test("A picture of exactly the source limit is taken and one byte more is refused", arguments: [0, 1])
    func theSourceLimitIsExact(extraBytes: Int) async throws {
        let picture = try #require(Data(base64Encoded: TestImage.onePixelPNG))
        let bytes = picture + Data(count: Constants.maxSourceBytes + extraBytes - picture.count)
        let expected = try #require(PlatformImage(data: picture).flatMap(ServerDetailsFeature.prepareLogo))
        let (store, file) = try chosenFileStore(bytes)
        defer { try? FileManager.default.removeItem(at: file) }

        for action in [ServerDetailsFeature.Action.logoFileChosen(file), .logoBytesChosen(bytes)] {
            await store.send(action)
            if extraBytes == 0 {
                await store.receive(\.logoPicked) { $0.pendingLogoData = expected }
                await store.send(.discardButtonTapped) { $0.pendingLogoData = nil }
            } else {
                await store.receive(\.logoPickFailed) { $0.errorMessage = L10n.ServerDetails.logoErrorTooLarge }
                await store.send(.discardButtonTapped) { $0.errorMessage = nil }
            }
        }
    }

    @Test
    func aPageRenamedToAPictureFailsTheLogoPick() async throws {
        let (store, file) = try chosenFileStore(Data(TestValue.htmlPage.utf8))
        defer { try? FileManager.default.removeItem(at: file) }

        await store.send(.logoFileChosen(file))
        await store.receive(\.logoPickFailed) {
            $0.errorMessage = L10n.ServerDetails.logoErrorTooLarge
        }
    }
}
