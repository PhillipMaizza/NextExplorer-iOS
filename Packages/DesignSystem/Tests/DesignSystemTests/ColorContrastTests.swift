@testable import DesignSystem
import SwiftUI
import Testing
import TestUtils

@Suite("Colour contrast")
@MainActor
struct ColorContrastTests {
    private static let textMinimum = 4.5
    private static let controlEdgeMinimum = 3.0

    private struct Page: Sendable {
        let scheme: ColorScheme
        let surface: Color
    }

    private func contrast(_ text: Color, on fill: Color, in scheme: ColorScheme) -> Double {
        text.contrast(on: fill, in: scheme)
    }

    @Test("initials stay readable on every person's fill", arguments: [ColorScheme.light, .dark])
    func initialsOnTheirFill(scheme: ColorScheme) {
        let people = (0 ..< 64).map { "person\($0)" }
        let unreadable = people.filter {
            contrast(.categoricalText(for: $0), on: .categoricalFill(for: $0), in: scheme) < Self.textMinimum
        }
        #expect(unreadable == [])
        #expect(Set(people.map(Color.categorical(for:))).count == Color.categoricalPalette.count)
    }

    @Test(
        "a running bar and a picked radio stand out from what they sit on",
        arguments: [ColorScheme.light, .dark],
        [
            (DSProgressState.running.tint, Color.regularRaisedLine),
            (DSSelectionIndicator.Mark.radio.selectedColor, .regularCard),
            (DSSelectionIndicator.Mark.radio.selectedColor, .backgroundSecondary),
        ]
    )
    func marksStandOut(scheme: ColorScheme, pair: (mark: Color, surface: Color)) {
        #expect(contrast(pair.mark, on: pair.surface, in: scheme) >= Self.controlEdgeMinimum)
    }

    @Test("white labels stay readable on filled buttons", arguments: [ColorScheme.light, .dark])
    func whiteOnFilledButtons(scheme: ColorScheme) {
        #expect(contrast(.white, on: .negativeFill, in: scheme) >= Self.textMinimum)
        #expect(contrast(.white, on: .positiveFill, in: scheme) >= Self.textMinimum)
    }

    @Test(
        "coloured labels stay readable on the secondary button's fill, on every surface",
        arguments: [ColorScheme.light, .dark].flatMap { scheme in
            [Color.regularCard, .backgroundPrimary, .backgroundSecondary, .sheetBackground, .regularRaisedSurface]
                .map { Page(scheme: scheme, surface: $0) }
        },
        [Color.negativeText, .positiveText, .accentText]
    )
    private func colouredLabelsOnButtonFill(page: Page, label: Color) {
        let fill = composited(.buttonFill, over: page.surface, in: page.scheme)
        #expect(contrast(label, on: fill, in: page.scheme) >= Self.textMinimum)
    }

    @Test(
        "status words stay readable on their tint",
        arguments: [ColorScheme.light, .dark].flatMap { scheme in
            [Color.regularCard, .backgroundPrimary, .backgroundSecondary].map { Page(scheme: scheme, surface: $0) }
        },
        [DSChip.Tone.green, .red, .gray, .amber]
    )
    private func statusWordsOnTheirTint(page: Page, tone: DSChip.Tone) {
        let fill = composited(tone.fill, over: page.surface, in: page.scheme)
        #expect(contrast(tone.text, on: fill, in: page.scheme) >= Self.textMinimum)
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

    @Test(
        "hints stay readable on every surface",
        arguments: [ColorScheme.light, .dark],
        [Color.regularField, .regularCard, .backgroundPrimary, .backgroundSecondary, .regularRaisedSurface]
    )
    func hintOnEverySurface(scheme: ColorScheme, surface: Color) {
        #expect(contrast(.tertiaryText, on: surface, in: scheme) >= Self.textMinimum)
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

    @Test(
        "a field's edge stands out from the field and the page",
        arguments: [ColorScheme.light, .dark],
        [Color.regularField, .regularCard, .regularChrome, .backgroundPrimary, .backgroundSecondary]
    )
    func fieldEdge(scheme: ColorScheme, surface: Color) {
        #expect(contrast(.fieldBorder, on: surface, in: scheme) >= Self.controlEdgeMinimum)
    }
}
