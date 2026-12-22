import DesignSystem
import Foundation
import Localization

public enum ServerSettingsMetrics {
    public static let maskedPassword = "••••••"
    public static let contentSpacing: CGFloat = .space32
    public static let horizontalPadding: CGFloat = .space16
    public static let rowSpacing: CGFloat = .space8
    public static let tagHorizontalPadding: CGFloat = .space8
    public static let tagVerticalPadding: CGFloat = .space2
    public static let tagFillOpacity: Double = .opacityWash

    /// Between the parts of a one line summary, such as a count and a size.
    public static func joined(_ parts: [String]) -> String {
        parts.joined(separator: L10n.ServerSettings.detailSeparator)
    }

    /// Between the fields of a form card, and the extra gap between a card's toggle and its first field.
    public static let fieldGroupSpacing: CGFloat = .space24
    public static let fieldGroupInset: CGFloat = .space12
    public static let indicatorSize: CGFloat = .iconSmall
    public static let choiceRowVerticalPadding: CGFloat = .space16
    public static let choiceRowSpacing: CGFloat = .space12
}
