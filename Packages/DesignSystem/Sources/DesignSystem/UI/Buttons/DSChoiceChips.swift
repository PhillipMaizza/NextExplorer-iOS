import SwiftUI

public struct DSChoiceChips<Option: Hashable>: View {
    private let options: [Option]
    private let selected: Option
    private let title: (Option) -> String
    private let onSelect: (Option) -> Void

    public init(
        _ options: [Option],
        selected: Option,
        title: @escaping (Option) -> String,
        onSelect: @escaping (Option) -> Void
    ) {
        self.options = options
        self.selected = selected
        self.title = title
        self.onSelect = onSelect
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: .space8) {
                ForEach(options, id: \.self) { chip($0) }
            }
        }
        .scrollClipDisabled()
        .hapticFeedback(.selection, trigger: selected)
    }

    private func chip(_ option: Option) -> some View {
        let isSelected = selected == option
        return Button { onSelect(option) } label: {
            Text(title(option))
                .type(.body2(.semibold), style: isSelected ? .custom(Color.onAccent) : .primaryOnSurface)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, .space16)
                .frame(minHeight: .size44)
                .background(
                    RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                        .fill(isSelected ? Color.accent : Color.backgroundPrimary)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    DSChoiceChips(["Never", "1 day", "1 month"], selected: "1 day", title: \.self) { _ in }
        .padding()
        .background(Color.backgroundSecondary)
}
