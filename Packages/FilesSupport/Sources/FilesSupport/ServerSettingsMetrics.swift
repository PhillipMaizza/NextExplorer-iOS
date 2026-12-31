import DesignSystem
import Foundation
import Localization

public enum ServerSettingsMetrics {
    public static let contentSpacing: CGFloat = .space32
    public static let horizontalPadding: CGFloat = .space16
    public static let rowSpacing: CGFloat = .space8

    /// Between the parts of a one line summary, such as a count and a size.
    public static func joined(_ parts: [String]) -> String {
        parts.joined(separator: L10n.ServerSettings.detailSeparator)
    }

    public static let choiceRowVerticalPadding: CGFloat = .space16
    public static let choiceRowSpacing: CGFloat = .space12
}
