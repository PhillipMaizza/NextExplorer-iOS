#if os(macOS)
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Mac text scale")
    struct MacTextScaleTests {
        @Test("the scale stays inside its range")
        func scaleIsClamped() {
            #expect(TextScale.clamped(0.5) == TextScale.range.lowerBound)
            #expect(TextScale.clamped(3) == TextScale.range.upperBound)
            #expect(TextScale.clamped(1.2) == 1.2)
        }

        @Test("body text grows with the scale")
        func bodyTextScales() {
            let body = Typography.TextType.body2(.regular)
            #expect(body.macPointSize(scale: 1) == 13)
            #expect(body.macPointSize(scale: 1.4) == 13 * 1.4)
        }

        @Test("large titles stop growing at the largest scaled size")
        func largeTitlesAreCapped() {
            #expect(Typography.TextType.display.macPointSize(scale: 1.4) == Typography.TextType.display
                .macPointSize(scale: 1))
            #expect(Typography.TextType.headline1.macPointSize(scale: 1.4) == TextScale.largestScaledPointSize)
        }

        @Test("native controls step up in size as the text grows")
        func nativeControlsFollowTheScale() {
            #expect(TextScale.controlSize(1) == .regular)
            #expect(TextScale.controlSize(1.2) == .large)
            #expect(TextScale.controlSize(1.4) == .extraLarge)
        }

        @Test("control heights grow with the text and keep their order")
        func controlHeightsScale() {
            let heights = ControlHeight.allCases.map(\.points)
            #expect(heights == heights.sorted())
            #expect(ControlHeight.regular.points(scale: 1.4) == ControlHeight.regular.points * 1.4)
        }
    }
#endif
