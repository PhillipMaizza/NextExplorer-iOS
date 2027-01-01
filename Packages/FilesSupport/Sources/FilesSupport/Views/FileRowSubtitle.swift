import DesignSystem
import SwiftUI

private enum Constants {
    static let wrappedLineLimit = 2
}

struct FileRowSubtitle: View {
    let text: String
    let wrapped: String?
    let warning: String?
    let isAvailableOffline: Bool
    let shouldWrapText: Bool

    var body: some View {
        HStack(spacing: .size6) {
            if isAvailableOffline {
                OfflineRowBadge()
            }
            if let wrapped {
                ViewThatFits(in: .horizontal) {
                    line(text, limit: 1)
                    line(wrapped, limit: Constants.wrappedLineLimit)
                }
            } else {
                line(text, limit: shouldWrapText ? nil : 1)
            }
        }
    }

    private func line(_ text: String, limit: Int?) -> some View {
        Text(marked(text))
            .type(.body3(.regular), style: .secondary)
            .lineLimit(limit)
            .lineSpacing(shouldWrapText ? .space4 : .zero)
    }

    private func marked(_ text: String) -> AttributedString {
        guard let warning else { return AttributedString(text) }
        var suffix = AttributedString(warning)
        suffix.foregroundColor = Color.negativeText
        return AttributedString(text + InspectorMetrics.separator) + suffix
    }
}

#Preview {
    VStack(alignment: .leading) {
        FileRowSubtitle(text: "1 MB", wrapped: nil, warning: nil, isAvailableOffline: true, shouldWrapText: false)
        FileRowSubtitle(
            text: "Photos",
            wrapped: nil,
            warning: "Last day",
            isAvailableOffline: false,
            shouldWrapText: true
        )
    }
    .padding()
}
