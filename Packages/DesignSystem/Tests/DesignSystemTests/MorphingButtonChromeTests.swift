@testable import DesignSystem
import Testing

@Suite("MorphingButtonChrome")
struct MorphingButtonChromeTests {
    @Test("progress 0 is the fully expanded capsule")
    func expanded() {
        let width = MorphingButtonChrome.width(progress: 0, expandedWidth: 300, height: 56)
        #expect(width == 300)
    }

    @Test("progress 1 is the fully collapsed circle")
    func collapsed() {
        let width = MorphingButtonChrome.width(progress: 1, expandedWidth: 300, height: 56)
        #expect(width == 56)
    }

    @Test("intermediate progress interpolates linearly between the two extremes")
    func midpoint() {
        let width = MorphingButtonChrome.width(progress: 0.5, expandedWidth: 300, height: 56)
        #expect(width == 178)
    }
}
