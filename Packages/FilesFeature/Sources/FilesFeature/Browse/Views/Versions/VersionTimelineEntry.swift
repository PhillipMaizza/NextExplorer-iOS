import DesignSystem
import SwiftUI

private enum Metrics {
    static let dotSize: CGFloat = .size16
    static let dotStroke: CGFloat = .borderWidthFocused
    static let lineWidth: CGFloat = .size2
    static let dotGap: CGFloat = .space12
    static let rowGap: CGFloat = .space16
    static let lineGap: CGFloat = .space4
}

struct VersionTimelineEntry<Content: View>: View {
    let isCurrent: Bool
    let isLast: Bool
    let line: Color
    var dot: Color?
    let surface: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: Metrics.dotGap) {
            Circle()
                .strokeBorder(isCurrent ? Color.accent : dot ?? line, lineWidth: Metrics.dotStroke)
                .background(Circle().fill(isCurrent ? Color.accent : surface))
                .frame(width: Metrics.dotSize, height: Metrics.dotSize)
                .padding(.top, .space2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Metrics.lineGap) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, isLast ? .zero : Metrics.rowGap)
        .background(alignment: .topLeading) {
            if !isLast {
                Rectangle()
                    .fill(line)
                    .frame(width: Metrics.lineWidth)
                    .padding(.top, Metrics.dotSize + .space2)
                    .padding(.leading, (Metrics.dotSize - Metrics.lineWidth) / 2)
            }
        }
    }
}

#Preview("Timeline") {
    VStack(alignment: .leading, spacing: .zero) {
        VersionTimelineEntry(isCurrent: true, isLast: false, line: .borderPrimary, surface: .backgroundSecondary) {
            Text(verbatim: "Current")
        }
        VersionTimelineEntry(isCurrent: false, isLast: true, line: .borderPrimary, surface: .backgroundSecondary) {
            Text(verbatim: "Earlier")
        }
    }
    .padding(.space24)
}
