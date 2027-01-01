import Localization
import NXTFoundation
import NXTSwiftUI
import SwiftUI

/// The favorite colour swatches, mirroring `FavoriteEditDialog.vue`'s `COLOR_PALETTE`. The
/// stored value is a `"#rrggbb"` string (or `nil` for the default); anything the palette
/// doesn't recognise still renders via `Color(hexString:)`.
public enum FavoriteColor {
    public struct Swatch: Identifiable, Equatable, Sendable {
        public let hex: String
        let fill: UInt32
        public let name: String

        public var id: String {
            hex
        }

        public var color: Color {
            Color(hex: fill)
        }
    }

    public static var palette: [Swatch] {
        [
            Swatch(hex: "#ff5e5a", fill: 0xFF5E5A, name: L10n.Favorites.editColorRed),
            Swatch(hex: "#ffb000", fill: 0xFFB000, name: L10n.Favorites.editColorOrange),
            Swatch(hex: "#ffde00", fill: 0xFFDE00, name: L10n.Favorites.editColorYellow),
            Swatch(hex: "#0bd336", fill: 0x0BD336, name: L10n.Favorites.editColorGreen),
            Swatch(hex: "#009cff", fill: 0x009CFF, name: L10n.Favorites.editColorBlue),
            Swatch(hex: "#d873fb", fill: 0xD873FB, name: L10n.Favorites.editColorPurple),
        ]
    }

    /// The colour a favorite's icon is tinted with. `nil` when no colour is set: the caller
    /// falls back to `Color.accent`.
    public static func resolve(_ hex: String?) -> Color? {
        guard let hex = hex?.trimmed, !hex.isEmpty else { return nil }
        if let swatch = palette.first(where: { $0.hex.caseInsensitiveCompare(hex) == .orderedSame }) {
            return swatch.color
        }
        return Color(hexString: hex)
    }

    public static func matches(_ stored: String?, _ hex: String?) -> Bool {
        switch (stored?.lowercased(), hex?.lowercased()) {
        case (nil, nil): true
        case let (a?, b?): a == b
        default: false
        }
    }
}
