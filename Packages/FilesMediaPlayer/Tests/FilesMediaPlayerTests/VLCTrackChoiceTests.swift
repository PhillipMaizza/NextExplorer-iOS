@testable import FilesMediaPlayer
import Foundation
import Localization
import Testing

@MainActor
struct VLCTrackChoiceTests {
    @Test
    func namesAndIndexesPairUp() {
        let tracks = VLCPlaybackController.choices(
            names: ["Disable", "English", "Français"],
            ids: [NSNumber(value: -1), NSNumber(value: 3), NSNumber(value: 4)]
        )

        #expect(tracks.map(\.id) == [-1, 3, 4])
        #expect(tracks.map(\.name) == ["Disable", "English", "Français"])
        #expect(tracks.map(\.title) == [L10n.Common.off, "English", "Français"])
    }

    @Test
    func missingOrMismatchedListsGiveNoTracks() {
        #expect(VLCPlaybackController.choices(names: nil, ids: nil).isEmpty)
        #expect(VLCPlaybackController.choices(names: ["A"], ids: ["x"]).isEmpty)
    }

    private struct MenuCase: Sendable, CustomTestStringConvertible {
        let audio: [VLCTrackChoice]
        let subtitles: [VLCTrackChoice]
        let expected: Bool

        var testDescription: String {
            "\(audio.map(\.name)) \(subtitles.map(\.name))"
        }
    }

    private enum Tracks {
        static let off = VLCTrackChoice(id: -1, name: "Disable")
        static let english = VLCTrackChoice(id: 3, name: "English")
        static let french = VLCTrackChoice(id: 4, name: "Français")
    }

    @Test("the menu needs another audio track or a real subtitle track", arguments: [
        MenuCase(audio: [Tracks.english], subtitles: [Tracks.off], expected: false),
        MenuCase(audio: [], subtitles: [], expected: false),
        MenuCase(audio: [Tracks.english, Tracks.french], subtitles: [Tracks.off], expected: true),
        MenuCase(audio: [Tracks.english], subtitles: [Tracks.off, Tracks.french], expected: true),
    ])
    private func theMenuNeedsAChoice(testCase: MenuCase) {
        #expect(VLCPlaybackController.hasChoices(audio: testCase.audio, subtitles: testCase.subtitles) == testCase
            .expected)
    }
}
