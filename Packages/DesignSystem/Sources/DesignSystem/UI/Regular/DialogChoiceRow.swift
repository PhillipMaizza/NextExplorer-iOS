import SwiftUI

private enum Metrics {
    static let minHeight: CGFloat = 46
    static let glyph: CGFloat = ActionMenuMetrics.iconSize
    static let tileShape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
}

public struct DialogChoiceRow: View {
    private let title: String
    private let subtitle: String?
    private let icon: Image
    private let isSelected: Bool
    private let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    public static let nestedIndent: CGFloat = .space16

    public init(
        _ title: String,
        subtitle: String? = nil,
        icon: Image,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                icon
                    .resizable()
                    .scaledToFit()
                    .regularSquare(Metrics.glyph)
                    .foregroundStyle(Color.primaryDS)
                    .regularSquare(.size32)
                    .background(Metrics.tileShape.fill(
                        colorScheme == .dark
                            ? Color.regularButtonRaised
                            : .regularSegment
                    ))
                VStack(alignment: .leading, spacing: .zero) {
                    Text(title).type(.body2(isSelected ? .semibold : .regular))
                    if let subtitle {
                        Text(subtitle).type(.caption(.regular), style: .secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                IconKit.checkmark
                    .fontWeight(.bold)
                    .foregroundStyle(Color.accentText)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, .space8)
            .regularMinHeight(points: Metrics.minHeight)
            .padding(.horizontal, .space16)
            .background(Color.accent.opacity(isSelected ? .opacitySelection : .zero))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview("Choice rows") {
    FormGroup {
        DialogChoiceRow("View only", subtitle: "Open and read. No copies.", icon: IconKit.eye, isSelected: false) {}
        DialogChoiceRow(
            "Can download",
            subtitle: "Open and download.",
            icon: IconKit.download,
            isSelected: true
        ) {}
        DialogChoiceRow("Custom", subtitle: "Choose each permission.", icon: IconKit.sliders, isSelected: false) {}
    }
    .padding(.space24)
    .previewCanvasWidth(.sheet)
}
