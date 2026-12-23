import CoreGraphics
import DesignSystem
import FilesSupport
import Testing

/// A picture too small to fill a grid well is drawn as an icon instead of stretched.
@MainActor
struct IconSizedPictureTests {
    private func image(side: Int) -> PlatformImage? {
        PlatformImageRenderer.image(size: CGSize(width: side, height: side), opaque: true) { _ in }
    }

    @Test("a favicon is icon sized up to 128 pixels, a larger picture fills the well", arguments: [
        (32, true), (128, true), (129, false),
    ])
    func iconSized(side: Int, expected: Bool) throws {
        #expect(try ThumbnailImage.isIconSized(#require(image(side: side))) == expected)
    }
}
