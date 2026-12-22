@testable import DesignSystem
import SwiftUI
import Testing

@Suite("Colour contrast")
@MainActor
struct ColorContrastTests {
    private static let textMinimum = 4.5
    private static let controlEdgeMinimum = 3.0

    private func contrast(_ text: Color, on fill: Color, in scheme: ColorScheme) -> Double {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let luminances = [text, fill].map { color in
            let resolved = color.resolve(in: environment)
            return 0.2126 * Double(resolved.linearRed)
                + 0.7152 * Double(resolved.linearGreen)
                + 0.0722 * Double(resolved.linearBlue)
        }.sorted()
        return (luminances[1] + 0.05) / (luminances[0] + 0.05)
    }

    @Test("initials stay readable on every person's fill", arguments: [ColorScheme.light, .dark])
    func initialsOnTheirFill(scheme: ColorScheme) {
        var seen = Set<Color>()
        for key in (0 ..< 64).map({ "person\($0)" }) {
            seen.insert(.categorical(for: key))
            #expect(contrast(.categoricalText(for: key), on: .categoricalFill(for: key), in: scheme) >= Self
                .textMinimum)
        }
        #expect(seen.count == Color.categoricalPalette.count)
    }

    @Test("white labels stay readable on filled buttons", arguments: [ColorScheme.light, .dark])
    func whiteOnFilledButtons(scheme: ColorScheme) {
        #expect(contrast(.white, on: .negativeFill, in: scheme) >= Self.textMinimum)
        #expect(contrast(.white, on: .positiveFill, in: scheme) >= Self.textMinimum)
    }

    @Test("coloured labels stay readable on the secondary button's fill, on a card and on the page")
    func colouredLabelsOnButtonFill() {
        for surface in [Color.regularCard, .backgroundPrimary] {
            let fill = composited(.buttonFill, over: surface, in: .light)
            for label in [Color.negativeText, .accentText] {
                #expect(contrast(label, on: fill, in: .light) >= Self.textMinimum)
            }
        }
    }

    @Test("status words stay readable on their tint", arguments: [ColorScheme.light, .dark])
    func statusWordsOnTheirTint(scheme: ColorScheme) {
        for surface in [Color.regularCard, .backgroundPrimary, .backgroundSecondary] {
            for tone in [DSChip.Tone.green, .red, .gray, .amber] {
                let fill = composited(tone.fill, over: surface, in: scheme)
                #expect(contrast(tone.text, on: fill, in: scheme) >= Self.textMinimum, "\(tone)")
            }
        }
    }

    @Test("an unavailable main button stays readable", arguments: [ColorScheme.light, .dark])
    func unavailableMainButton(scheme: ColorScheme) {
        #expect(contrast(.unavailableText, on: .unavailableFill, in: scheme) >= Self.textMinimum)
    }

    @Test(
        "status text stays readable on the page and on cards",
        arguments: [ColorScheme.light, .dark],
        [Color.regularChrome, .regularCard, .backgroundPrimary, .backgroundSecondary]
    )
    func statusTextOnEverySurface(scheme: ColorScheme, surface: Color) {
        #expect(contrast(.negativeText, on: surface, in: scheme) >= Self.textMinimum)
        #expect(contrast(.positiveText, on: surface, in: scheme) >= Self.textMinimum)
        #expect(contrast(.accentText, on: surface, in: scheme) >= Self.textMinimum)
    }

    @Test("hints stay readable on every surface", arguments: [ColorScheme.light, .dark])
    func hintOnEverySurface(scheme: ColorScheme) {
        for surface in [
            Color.regularField,
            .regularCard,
            .backgroundPrimary,
            .backgroundSecondary,
            .regularRaisedSurface,
        ] {
            #expect(contrast(.tertiaryText, on: surface, in: scheme) >= Self.textMinimum)
        }
    }

    private func composited(_ fill: Color, over surface: Color, in scheme: ColorScheme) -> Color {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let top = fill.resolve(in: environment)
        let bottom = surface.resolve(in: environment)
        let alpha = Double(top.opacity)
        func mix(_ channel: KeyPath<Color.Resolved, Float>) -> Double {
            Double(top[keyPath: channel]) * alpha + Double(bottom[keyPath: channel]) * (1 - alpha)
        }
        return Color(.sRGB, red: mix(\.red), green: mix(\.green), blue: mix(\.blue))
    }

    @Test("a field's edge stands out from the field and the page", arguments: [ColorScheme.light, .dark])
    func fieldEdge(scheme: ColorScheme) {
        for surface in [Color.regularField, .regularCard, .regularChrome, .backgroundPrimary, .backgroundSecondary] {
            #expect(contrast(.fieldBorder, on: surface, in: scheme) >= Self.controlEdgeMinimum)
        }
    }
}
