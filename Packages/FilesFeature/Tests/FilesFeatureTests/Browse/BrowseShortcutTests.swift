import DesignSystem
@testable import FilesFeature
import SwiftUI
import Testing

struct BrowseShortcutTests {
    @Test
    func modifiersReadInTheOrderTheMenuBarShows() {
        #expect(BrowseShortcut.newFolder.glyphs == "\u{21E7}\u{2318}N")
        #expect(BrowseShortcut.newFile.glyphs == "\u{2325}\u{2318}N")
        #expect(KeyboardShortcut("k", modifiers: [.command, .control, .option, .shift])
            .glyphs == "\u{2303}\u{2325}\u{21E7}\u{2318}K")
    }

    @Test
    func aPlainCommandShortcutShowsOneGlyph() {
        #expect(BrowseShortcut.paste.glyphs == "\u{2318}V")
    }

    @Test
    func namedKeysShowTheirMenuGlyph() {
        #expect(KeyboardShortcut(.delete).glyphs == "\u{2318}\u{232B}")
        #expect(KeyboardShortcut(.downArrow, modifiers: .command).glyphs == "\u{2318}\u{2193}")
        #expect(KeyboardShortcut(.return, modifiers: []).glyphs == "\u{21A9}")
    }
}
