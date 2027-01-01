import DesignSystem
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing

struct GalleryImagePhaseTests {
    private let image = PlatformImage()

    @Test("Only a streaming or finished image can be shown, and only the finished one is final")
    func phasesShowAndFinishTheImage() {
        #expect(GalleryImagePhase.loading.displayImage == nil)
        #expect(GalleryImagePhase.gif(URL(fileURLWithPath: "/a.gif")).displayImage == nil)
        #expect(GalleryImagePhase.failed("x").displayImage == nil)
        #expect(GalleryImagePhase.streaming(image).displayImage === image)
        #expect(GalleryImagePhase.loaded(image).displayImage === image)

        #expect(!GalleryImagePhase.loading.hasImage)
        #expect(GalleryImagePhase.streaming(image).hasImage)
        #expect(GalleryImagePhase.loaded(image).hasImage)

        #expect(!GalleryImagePhase.streaming(image).isFinal)
        #expect(GalleryImagePhase.loaded(image).isFinal)
        #expect(!GalleryImagePhase.loading.isFinal)
        #expect(!GalleryImagePhase.failed("x").isFinal)
    }

    @Test("A server error keeps its own message, anything else gets the generic one")
    func loadFailureKeepsTheServerMessage() {
        let server = FilesClientError.server(statusCode: 500)

        #expect(GalleryImagePhase.loadFailure(server) == .failed(server.userMessage))
        #if os(macOS)
            let generic = L10n.Gallery.checkConnection
        #else
            let generic = L10n.Gallery.loadFailed
        #endif
        #expect(GalleryImagePhase.loadFailure(CancellationError()) == .failed(generic))
    }
}
