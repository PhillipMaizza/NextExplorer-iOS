@testable import DesignSystem
import Foundation
import Testing

@Suite("MorphingButtonChrome")
struct MorphingButtonChromeTests {
    @Test(
        "progress runs linearly from the expanded capsule at 0 to the collapsed circle at 1",
        arguments: [(0, 300), (0.25, 239), (0.5, 178), (1, 56)] as [(CGFloat, CGFloat)]
    )
    func interpolatesTheWidth(progress: CGFloat, expected: CGFloat) {
        #expect(MorphingButtonChrome.width(progress: progress, expandedWidth: 300, height: 56) == expected)
    }
}
