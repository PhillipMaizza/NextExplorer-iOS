import SwiftUI

/// Semantic color tokens, extended directly on `Color` rather than wrapped in a
/// namespace type. Light/dark comes from the asset catalog's appearance variants.
public extension Color {
    /// Actionable items (links, selected picker segment).
    static let accent = Color("Accent", bundle: .module)
    /// Accent tuned for use AS TEXT/inline glyphs on the app backgrounds: the same gold in dark
    /// mode, but a darker gold in light mode where the brand gold on white measures ~2:1 and
    /// fails WCAG AA. `Color.accent` stays the brand fill; this is only for foreground text.
    static let accentText = Color("AccentText", bundle: .module)
    /// Text, icons and spinners on an `accent` fill, which stays light in both appearances.
    static let onAccent = Color.black
    static let primaryDS = Color("TextPrimary", bundle: .module)
    static let secondaryDS = Color("TextSecondary", bundle: .module)
    /// Tertiary text, dimmer than `secondaryDS`, no asset of its own so it stays a
    /// derived tone rather than a third hand tuned light/dark pair to maintain.
    static let tertiaryDS = Color.secondaryDS.opacity(.opacityMuted)
    #if os(macOS)
        static let secondaryText = Color.regularChromeSecondary
        static let tertiaryText = Color.regularChromeTertiary
    #else
        static let secondaryText = Color.secondaryDS
        static let tertiaryText = Color.tertiaryDS
    #endif
    static let positive = Color("Success", bundle: .module)
    static let attention = Color("Warning", bundle: .module)
    static let negative = Color("Danger", bundle: .module)
    static let positiveFill = Color("SuccessFill", bundle: .module)
    static let negativeFill = Color("DangerFill", bundle: .module)
    /// Danger/success tuned for use AS TEXT: lighter in dark mode so error/success copy stays
    /// AA legible on the elevated dark `backgroundSecondary` surface, where the saturated fill
    /// colors fall below 4.5:1. `Color.negative`/`Color.positive` stay the fill/icon colors,
    /// which must keep white on fill contrast.
    static let negativeText = Color("DangerText", bundle: .module)
    static let positiveText = Color("SuccessText", bundle: .module)
    static let backgroundPrimary = Color("Background", bundle: .module)
    static let backgroundSecondary = Color("Surface", bundle: .module)
    /// Default element divider/border.
    static let borderPrimary = Color("Border", bundle: .module)
    static let fieldBorder = Color("FieldBorder", bundle: .module)
    static let buttonFill = Color("ButtonFill", bundle: .module)
    static let buttonNegativeText = Color("ButtonDangerText", bundle: .module)
    static let buttonAccentText = Color("ButtonAccentText", bundle: .module)
    static let primaryInverted = Color("TextPrimaryInverted", bundle: .module)
}
