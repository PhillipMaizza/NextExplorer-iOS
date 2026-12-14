#if os(macOS)
    import DesignSystem
    import Localization
    import SwiftUI

    public struct MacPeekHint: View {
        let key: String
        let title: String

        public init(key: String, title: String) {
            self.key = key
            self.title = title
        }

        public var body: some View {
            HStack(spacing: .space4) {
                RegularKeyHint(key)
                Text(title).type(.caption(.regular), style: .secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private struct MacPeekCardChrome: ViewModifier {
        private var shape: RoundedRectangle {
            RoundedRectangle(cornerRadius: MacPeekMetrics.radius, style: .continuous)
        }

        func body(content: Content) -> some View {
            content
                .frame(maxWidth: MacPeekMetrics.maxWidth, maxHeight: MacPeekMetrics.maxHeight)
                .background(Color.regularCard, in: shape)
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color.regularLine))
                .shadow(
                    color: .black.opacity(MacPeekMetrics.shadowOpacity),
                    radius: MacPeekMetrics.shadowRadius,
                    y: MacPeekMetrics.shadowOffset
                )
        }
    }

    public extension View {
        func macPeekCardChrome() -> some View {
            modifier(MacPeekCardChrome())
        }
    }

    #Preview {
        MacPeekHint(key: MacShortcutHint.escape, title: L10n.Common.close)
            .padding(MacPeekMetrics.margin)
            .macPeekCardChrome()
    }
#endif
