#if os(macOS)
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Mac text scale")
    struct MacTextScaleTests {
        @Test("the scale stays inside its range", arguments: [
            (CGFloat(0.5), TextScale.range.lowerBound), (CGFloat(3), TextScale.range.upperBound), (CGFloat(1.2), 1.2),
        ])
        func scaleIsClamped(scale: CGFloat, expected: CGFloat) {
            #expect(TextScale.clamped(scale) == expected)
        }

        @Test("large titles stop growing at the largest scaled size")
        func largeTitlesAreCapped() {
            #expect(Typography.TextType.display.regularPointSize(scale: 1.4) == Typography.TextType.display
                .regularPointSize(scale: 1))
            #expect(Typography.TextType.headline1.regularPointSize(scale: 1.4) == TextScale.largestScaledPointSize)
        }

        @Test("native controls step up in size as the text grows", arguments: [
            (CGFloat(1), ControlSize.regular), (CGFloat(1.2), .large), (CGFloat(1.4), .extraLarge),
        ])
        func nativeControlsFollowTheScale(scale: CGFloat, expected: ControlSize) {
            #expect(TextScale.controlSize(scale) == expected)
        }

        @Test("control heights grow with the text and keep their order")
        func controlHeightsScale() {
            let heights = ControlHeight.allCases.map(\.points)
            #expect(heights == heights.sorted())
            #expect(ControlHeight.regular.points(scale: 1.4) == ControlHeight.regular.points * 1.4)
        }
    }
#endif
