#if os(iOS)
    import DesignSystem
    import Runestone
    import SwiftUI
    import UIKit

    final class ClearGutterTheme: Runestone.Theme {
        private let base = DefaultTheme()

        let font: UIFont
        let lineNumberFont: UIFont

        init() {
            font = UIFontMetrics.default.scaledFont(for: base.font)
            lineNumberFont = UIFontMetrics.default.scaledFont(for: base.lineNumberFont)
        }

        var textColor: UIColor {
            base.textColor
        }

        var gutterBackgroundColor: UIColor {
            .clear
        }

        var gutterHairlineColor: UIColor {
            .clear
        }

        var lineNumberColor: UIColor {
            UIColor(Color.tertiaryText)
        }

        var selectedLineBackgroundColor: UIColor {
            base.selectedLineBackgroundColor
        }

        var selectedLinesLineNumberColor: UIColor {
            base.selectedLinesLineNumberColor
        }

        var selectedLinesGutterBackgroundColor: UIColor {
            .clear
        }

        var invisibleCharactersColor: UIColor {
            base.invisibleCharactersColor
        }

        var pageGuideHairlineColor: UIColor {
            base.pageGuideHairlineColor
        }

        var pageGuideBackgroundColor: UIColor {
            base.pageGuideBackgroundColor
        }

        var markedTextBackgroundColor: UIColor {
            base.markedTextBackgroundColor
        }

        func textColor(for highlightName: String) -> UIColor? {
            highlightName.hasPrefix("comment") ? UIColor(Color.syntaxComment) : base.textColor(for: highlightName)
        }

        func fontTraits(for highlightName: String) -> FontTraits {
            base.fontTraits(for: highlightName)
        }
    }
#endif
