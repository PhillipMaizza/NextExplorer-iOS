import SwiftUI

private enum Constants {
    static let tertiaryOpacity: Double = 0.6
}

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
    static let tertiaryDS = Color.secondaryDS.opacity(Constants.tertiaryOpacity)
    #if os(macOS)
        static let secondaryText = Color.macChromeSecondary
        static let tertiaryText = Color.macChromeTertiary
        static let disabledText = Color.macChromeDisabled
    #else
        static let secondaryText = Color.secondaryDS
        static let tertiaryText = Color.tertiaryDS
        static let disabledText = Color.tertiaryDS
    #endif
    static let positive = Color("Success", bundle: .module)
    static let attention = Color("Warning", bundle: .module)
    /// Negative/error feedback.
    static let negative = Color("Danger", bundle: .module)
    /// Danger/success tuned for use AS TEXT: lighter in dark mode so error/success copy stays
    /// AA legible on the elevated dark `backgroundSecondary` surface, where the saturated fill
    /// colors fall below 4.5:1. `Color.negative`/`Color.positive` stay the fill/icon colors,
    /// which must keep white on fill contrast.
    static let negativeText = Color("DangerText", bundle: .module)
    static let positiveText = Color("SuccessText", bundle: .module)
    /// Default screen background.
    static let backgroundPrimary = Color("Background", bundle: .module)
    static let backgroundSecondary = Color("Surface", bundle: .module)
    /// Default element divider/border (input fields, dividers).
    static let borderPrimary = Color("Border", bundle: .module)
    static let primaryInverted = Color("TextPrimaryInverted", bundle: .module)
    static let secondaryInverted = Color("TextSecondaryInverted", bundle: .module)
}
