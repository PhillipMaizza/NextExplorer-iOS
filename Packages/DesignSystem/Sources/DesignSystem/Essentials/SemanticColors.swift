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
    static let syntaxKeyword = Color("SyntaxKeyword", bundle: .module)
    static let syntaxString = Color("SyntaxString", bundle: .module)
    static let syntaxNumber = Color("SyntaxNumber", bundle: .module)
    static let syntaxComment = Color("SyntaxComment", bundle: .module)
    static let syntaxFunction = Color("SyntaxFunction", bundle: .module)
    static let syntaxType = Color("SyntaxType", bundle: .module)
    static let syntaxProperty = Color("SyntaxProperty", bundle: .module)
    static let syntaxLink = Color("SyntaxLink", bundle: .module)
    /// Text, icons and spinners on an `accent` fill, which stays light in both appearances.
    static let onAccent = Color.black
    static let primaryDS = Color("TextPrimary", bundle: .module)
    static let secondaryDS = Color("RegularChromeSecondary", bundle: .module)
    static let tertiaryText = Color("RegularChromeTertiary", bundle: .module)
    static let positive = Color("Success", bundle: .module)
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
    static let sheetBackground = Color("SheetBackground", bundle: .module)
    /// Default element divider/border.
    static let borderPrimary = Color("Border", bundle: .module)
    static let fieldBorder = Color("FieldBorder", bundle: .module)
    static let buttonFill = Color("ButtonFill", bundle: .module)
    static let unavailableFill = Color("UnavailableFill", bundle: .module)
    static let unavailableText = Color("UnavailableText", bundle: .module)
    static let primaryInverted = Color("TextPrimaryInverted", bundle: .module)
}
