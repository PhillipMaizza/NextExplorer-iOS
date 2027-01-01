import CoreModels
import SwiftUI

public struct DSRadioRow: View {
    private let title: String
    private let subtitle: String?
    private let icon: Image?
    private let mark: DSSelectionIndicator.Mark
    private let isMonospaced: Bool
    private let verticalPadding: CGFloat
    private let isSelected: Bool
    private let action: () -> Void

    public init(
        title: String,
        subtitle: String? = nil,
        icon: Image? = nil,
        mark: DSSelectionIndicator.Mark = .radio,
        isMonospaced: Bool = false,
        verticalPadding: CGFloat = .space16,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.mark = mark
        self.isMonospaced = isMonospaced
        self.verticalPadding = verticalPadding
        self.isSelected = isSelected
        self.action = action
    }

    private var titleType: Typography.TextType {
        let weight: Typography.Trait = isSelected && mark == .radio ? .semibold : .regular
        return isMonospaced ? .body3(weight) : .body2(weight)
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: RowMetrics.iconSpacing) {
                if let icon {
                    icon
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Color.secondaryDS)
                        .regularSquare(.size20)
                        .frame(minWidth: RowMetrics.iconColumn)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: .space2) {
                    Text(title)
                        .type(titleType, style: .primaryOnSurface)
                        .monospaced(isMonospaced)
                    if let subtitle {
                        Text(subtitle).type(.body3(.regular), style: .secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                DSSelectionIndicator(isSelected: isSelected, mark: mark)
            }
            .padding(.vertical, verticalPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .animation(DSMotion.stateFade, value: isSelected)
        .hapticFeedback(.selection, trigger: isSelected)
    }
}

#Preview {
    VStack(spacing: .zero) {
        DSRadioRow(title: "Name", icon: IconKit.textformat, isSelected: true) {}
        Divider()
        DSRadioRow(title: "Size", subtitle: "Largest first", icon: IconKit.drive, isSelected: false) {}
        Divider()
        DSRadioRow(title: "/srv/photos", mark: .check, isMonospaced: true, isSelected: true) {}
    }
    .padding(.horizontal, .space16)
    .background(Color.backgroundSecondary)
}
