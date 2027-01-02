import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesPreview
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct GalleryImageFeatureTests {
    private enum Constants {
        static let target: CGFloat = 256
    }

    private let serverURL = URL(string: TestHost.serverURLString)!
    private let photo = FileItem(
        name: TestFile.screenshot, path: SampleName.documents, dateModified: MockDate.date, size: 4096,
        kind: TestKind.png
    )

    private func load(
        _ item: FileItem? = nil,
        isNear: Bool = true,
        phaseOverride: GalleryImagePhase? = nil
    ) -> GalleryImageFeature.Action {
        .loadRequested(.init(
            item: item ?? photo, serverURL: serverURL, isNear: isNear, target: Constants.target,
            phaseOverride: phaseOverride
        ))
    }

    private func makeStore(
        _ state: GalleryImageFeature.State = .init(),
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<GalleryImageFeature> {
        TestStore(initialState: state) {
            GalleryImageFeature()
        } withDependencies: {
            $0.offlineFileStore.localURL = { _ in nil }
            $0.offlineFileStore.localURLIgnoringStaleness = { _ in nil }
            configure(&$0)
        }
    }

    @Test
    func anOverrideReplacesTheLoad() async {
        let store = makeStore()
        await store.send(load(phaseOverride: .failed("x"))) { $0.phase = .failed("x") }
    }

    @Test
    func aPageOutsideTheWindowReleasesItsImage() async throws {
        let image = try #require(PlatformImageRenderer.image(size: .init(width: 4, height: 4), opaque: true) { _ in })
        let store = makeStore(.init(phase: .loaded(image), loadedSignature: photo.cacheSignature))
        await store.send(load(isNear: false)) { $0.phase = .loading }
    }

    @Test
    func streamedFramesShowAsTheyArriveAndTheLastOneStays() async throws {
        let rough = try #require(PlatformImageRenderer.image(size: .init(width: 2, height: 2), opaque: true) { _ in })
        let sharp = try #require(PlatformImageRenderer.image(size: .init(width: 4, height: 4), opaque: true) { _ in })
        let asked = LockIsolated<[CGFloat]>([])
        let store = makeStore {
            $0.connectivity = ConnectivityClient(isOnline: { true }, events: { AsyncStream { $0.finish() } })
            $0.imageStream.frames = { _, target in
                asked.withValue { $0.append(target) }
                return AsyncThrowingStream { continuation in
                    continuation.yield(rough)
                    continuation.yield(sharp)
                    continuation.finish()
                }
            }
        }
        await store.send(load()) { $0.loadedSignature = photo.cacheSignature }
        await store.receive(\.phaseChanged) { $0.phase = .streaming(rough) }
        await store.receive(\.phaseChanged) { $0.phase = .streaming(sharp) }
        await store.receive(\.phaseChanged) { $0.phase = .loaded(sharp) }
        #expect(asked.value == [Constants.target])
    }

    @Test
    func aGIFLoadsItsFileForPlayback() async {
        let gif = FileItem(
            name: "loop.gif", path: SampleName.documents, dateModified: MockDate.date, size: 10, kind: TestKind.gif
        )
        let file = URL(fileURLWithPath: "/tmp/\(TestID.name()).gif")
        let store = makeStore { $0.filesClient.previewFile = { _, _ in file } }
        await store.send(load(gif)) { $0.loadedSignature = gif.cacheSignature }
        await store.receive(\.phaseChanged) { $0.phase = .gif(file) }
    }

    @Test
    func aFailedDownloadOffersTheServersMessage() async {
        let store = makeStore {
            $0.connectivity = ConnectivityClient(isOnline: { false }, events: { AsyncStream { $0.finish() } })
            $0.filesClient.previewFile = { _, _ in throw FilesClientError.sessionExpired }
        }
        await store.send(load()) { $0.loadedSignature = photo.cacheSignature }
        await store.receive(\.phaseChanged) { $0.phase = .failed(FilesClientError.sessionExpired.userMessage) }
    }

    @Test
    func aKeptCopyThatCannotBeDecodedShowsTheDecodeFailure() async throws {
        let garbage = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        try Data("not an image".utf8).write(to: garbage)
        let store = makeStore {
            $0.offlineFileStore.localURL = { _ in garbage }
        }
        await store.send(load()) { $0.loadedSignature = photo.cacheSignature }
        await store.receive(\.phaseChanged) { $0.phase = .decodeFailure }
    }

    @Test
    func retryGoesBackToLoadingAndBumpsTheAttempt() async {
        let store = makeStore(.init(phase: .failed("x")))
        await store.send(.retryButtonTapped) {
            $0.phase = .loading
            $0.attempt = 1
        }
    }

    @Test("Swiping back to a photo that was still sharpening starts its download again")
    func anInterruptedStreamResumes() async throws {
        let rough = try #require(PlatformImageRenderer.image(size: .init(width: 2, height: 2), opaque: true) { _ in })
        let sharp = try #require(PlatformImageRenderer.image(size: .init(width: 4, height: 4), opaque: true) { _ in })
        let state = GalleryImageFeature.State(phase: .streaming(rough), loadedSignature: photo.cacheSignature)
        let store = makeStore(state) {
            $0.connectivity = ConnectivityClient(isOnline: { true }, events: { AsyncStream { $0.finish() } })
            $0.imageStream.frames = { _, _ in
                AsyncThrowingStream { continuation in
                    continuation.yield(sharp)
                    continuation.finish()
                }
            }
        }
        await store.send(load())
        await store.receive(\.phaseChanged) { $0.phase = .streaming(sharp) }
        await store.receive(\.phaseChanged) { $0.phase = .loaded(sharp) }
    }

    @Test("A download that breaks off is fetched whole instead of showing half a photo as final")
    func aTruncatedStreamFallsBackToTheFile() async throws {
        let rough = try #require(PlatformImageRenderer.image(size: .init(width: 2, height: 2), opaque: true) { _ in })
        let store = makeStore {
            $0.connectivity = ConnectivityClient(isOnline: { true }, events: { AsyncStream { $0.finish() } })
            $0.imageStream.frames = { _, _ in
                AsyncThrowingStream { continuation in
                    continuation.yield(rough)
                    continuation.finish(throwing: URLError(.networkConnectionLost))
                }
            }
            $0.filesClient.previewFile = { _, _ in throw FilesClientError.offline }
        }
        await store.send(load()) { $0.loadedSignature = photo.cacheSignature }
        await store.receive(\.phaseChanged) { $0.phase = .streaming(rough) }
        await store.receive(\.phaseChanged) { $0.phase = .loadFailure(FilesClientError.offline) }
    }
}
