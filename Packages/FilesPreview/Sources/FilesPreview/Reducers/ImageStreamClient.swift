import Dependencies
import DependenciesMacros
import DesignSystem
import Foundation

@DependencyClient
struct ImageStreamClient: Sendable {
    var frames: @Sendable (_ url: URL, _ maxPixelDimension: CGFloat)
        -> AsyncThrowingStream<PlatformImage, any Error> = { _, _ in
            AsyncThrowingStream { $0.finish() }
        }
}

extension ImageStreamClient: DependencyKey {
    static let liveValue = ImageStreamClient(frames: { url, maxPixelDimension in
        ProgressiveImageLoader.frames(
            url: url,
            cookies: HTTPCookieStorage.appSession.cookies(for: url) ?? [],
            maxPixelDimension: maxPixelDimension
        )
    })
    static let testValue = ImageStreamClient()
}

extension DependencyValues {
    var imageStream: ImageStreamClient {
        get { self[ImageStreamClient.self] }
        set { self[ImageStreamClient.self] = newValue }
    }
}
