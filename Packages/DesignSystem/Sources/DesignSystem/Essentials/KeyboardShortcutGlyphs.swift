import SwiftUI

public extension KeyboardShortcut {
    var glyphs: String {
        let marks: [(modifier: EventModifiers, glyph: String)] = [
            (.control, "\u{2303}"),
            (.option, "\u{2325}"),
            (.shift, "\u{21E7}"),
            (.command, "\u{2318}"),
        ]
        let prefix = marks.filter { modifiers.contains($0.modifier) }.map(\.glyph).joined()
        return prefix + Self.keyGlyph(key)
    }

    private static func keyGlyph(_ key: KeyEquivalent) -> String {
        let named: [(key: KeyEquivalent, glyph: String)] = [
            (.delete, "\u{232B}"),
            (.deleteForward, "\u{2326}"),
            (.return, "\u{21A9}"),
            (.escape, "\u{238B}"),
            (.tab, "\u{21E5}"),
            (.space, "\u{2423}"),
            (.upArrow, "\u{2191}"),
            (.downArrow, "\u{2193}"),
            (.leftArrow, "\u{2190}"),
            (.rightArrow, "\u{2192}"),
        ]
        return named.first { $0.key == key }?.glyph ?? String(key.character).uppercased()
    }
}
