#if os(macOS)
    import SwiftUI

    public struct RegularKeyHint: View {
        private let text: String
        private let isHighlighted: Bool

        public init(_ text: String, isHighlighted: Bool = false) {
            self.text = text
            self.isHighlighted = isHighlighted
        }

        public var body: some View {
            Text(text)
                .type(.caption(.semibold))
                .monospacedDigit()
                .foregroundStyle(isHighlighted ? Color.accent : Color.regularChromeSecondary)
                .padding(.horizontal, .space8)
                .padding(.vertical, .space2)
                .background(
                    RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                        .fill(Color.regularChromeButton)
                )
        }
    }

    #Preview("Key hints") {
        HStack(spacing: .space8) {
            RegularKeyHint("\u{2318}1", isHighlighted: true)
            RegularKeyHint("\u{2318}2")
            RegularKeyHint("\u{2318},")
        }
        .padding()
        .background(Color.regularChrome)
    }
#endif
