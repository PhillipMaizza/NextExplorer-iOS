import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import NetworkClient

enum GalleryImagePhase: Equatable {
    case loading
    case streaming(PlatformImage)
    case loaded(PlatformImage)
    case gif(URL)
    case failed(String)

    var displayImage: PlatformImage? {
        switch self {
        case let .streaming(image), let .loaded(image): image
        default: nil
        }
    }

    var hasImage: Bool {
        displayImage != nil
    }

    var isFinal: Bool {
        if case .loaded = self {
            true
        } else {
            false
        }
    }

    static func loadFailure(_ error: any Error) -> Self {
        .failed((error as? FilesClientError)?.userMessage ?? FailureCopy.unreachable)
    }

    static var decodeFailure: Self {
        .failed(FailureCopy.undecodable)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case (.loading, .loading): true
        case let (.streaming(left), .streaming(right)), let (.loaded(left), .loaded(right)): left === right
        case let (.gif(left), .gif(right)): left == right
        case let (.failed(left), .failed(right)): left == right
        default: false
        }
    }
}

private enum FailureCopy {
    static var unreachable: String {
        Platform.isMac ? L10n.Gallery.checkConnection : L10n.Gallery.loadFailed
    }

    static var undecodable: String {
        Platform.isMac ? L10n.Gallery.decodeFailed : L10n.Gallery.loadFailed
    }
}

@Reducer
struct GalleryImageFeature {
    @ObservableState
    struct State: Equatable {
        var phase = GalleryImagePhase.loading
        var loadedSignature: String?
        var attempt = 0
    }

    struct Load {
        let item: FileItem
        let serverURL: URL
        let isNear: Bool
        let target: CGFloat
        let phaseOverride: GalleryImagePhase?
    }

    @CasePathable
    enum Action {
        case loadRequested(Load)
        case retryButtonTapped
        case phaseChanged(GalleryImagePhase)
    }

    @Dependency(\.filesClient) private var filesClient
    @Dependency(\.offlineFileStore) private var offlineFileStore
    @Dependency(\.connectivity) private var connectivity
    @Dependency(\.imageStream) private var imageStream

    var body: some Reducer<State, Action> {
        Reduce(update)
    }

    private func update(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .loadRequested(load):
            if let phaseOverride = load.phaseOverride {
                state.phase = phaseOverride
                return .none
            }
            guard load.isNear else {
                state.phase = .loading
                return .none
            }
            if state.loadedSignature != load.item.cacheSignature {
                state.loadedSignature = load.item.cacheSignature
                state.phase = .loading
            }
            switch state.phase {
            case .loading, .streaming: break
            default: return .none
            }
            return .run { send in await self.load(load, send: send) }

        case .retryButtonTapped:
            state.phase = .loading
            state.attempt += 1
            return .none

        case let .phaseChanged(phase):
            state.phase = phase
            return .none
        }
    }

    private func load(_ load: Load, send: Send<Action>) async {
        if load.item.kind.lowercased() == "gif" {
            await loadGIF(load, send: send)
            return
        }
        guard let source = await resolveSource(load) else { return }
        switch source {
        case let .local(localURL):
            await decode(localURL, target: load.target, send: send)
        case .download:
            await decodeViaPreviewFile(load, send: send)
        case let .stream(streamURL):
            await stream(streamURL, load: load, send: send)
        }
    }

    private func loadGIF(_ load: Load, send: Send<Action>) async {
        do {
            let fileURL = try await filesClient.previewFile(load.serverURL, load.item)
            if !Task.isCancelled {
                await send(.phaseChanged(.gif(fileURL)))
            }
        } catch {
            noteSessionExpiry(error)
            if !Task.isCancelled {
                await send(.phaseChanged(.loadFailure(error)))
            }
        }
    }

    private func resolveSource(_ load: Load) async -> GalleryImageSource? {
        let item = load.item
        let serverURL = load.serverURL
        let store = offlineFileStore
        let isOnline = connectivity.isOnline()
        let source = await Task.detached(priority: .userInitiated) {
            GalleryImageSource.resolve(
                item: item,
                serverURL: serverURL,
                verifiedCopy: store.localURL(item),
                anyPinnedCopy: store.localURLIgnoringStaleness(item),
                isOnline: isOnline
            )
        }.value
        return Task.isCancelled ? nil : source
    }

    private func stream(_ url: URL, load: Load, send: Send<Action>) async {
        var lastFrame: PlatformImage?
        do {
            for try await frame in imageStream.frames(url, load.target) {
                if Task.isCancelled {
                    return
                }
                lastFrame = frame
                await send(.phaseChanged(.streaming(frame)))
            }
        } catch {
            lastFrame = nil
        }
        if Task.isCancelled {
            return
        }
        if let lastFrame {
            await send(.phaseChanged(.loaded(lastFrame)))
            return
        }
        await decodeViaPreviewFile(load, send: send)
    }

    private func decode(_ fileURL: URL, target: CGFloat, send: Send<Action>) async {
        let decoded = await Task.detached(priority: .userInitiated) {
            ImageDownsampling.image(from: fileURL, maxPixelDimension: target)
        }.value
        if Task.isCancelled {
            return
        }
        await send(.phaseChanged(decoded.map(GalleryImagePhase.loaded) ?? .decodeFailure))
    }

    private func decodeViaPreviewFile(_ load: Load, send: Send<Action>) async {
        do {
            try await decode(filesClient.previewFile(load.serverURL, load.item), target: load.target, send: send)
        } catch {
            noteSessionExpiry(error)
            if !Task.isCancelled {
                await send(.phaseChanged(.loadFailure(error)))
            }
        }
    }
}
