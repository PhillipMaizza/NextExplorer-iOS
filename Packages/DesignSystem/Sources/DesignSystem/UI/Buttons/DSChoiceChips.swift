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
        ViewThatFits(in: .horizontal) {
            rows(of: options.count)
            rows(of: (options.count + 1) / 2)
            VStack(spacing: .space8) { chips(options) }
        }
        .hapticFeedback(.selection, trigger: selected)
    }

    private func rows(of length: Int) -> some View {
        Grid(horizontalSpacing: .space8, verticalSpacing: .space8) {
            ForEach(Array(stride(from: 0, to: options.count, by: max(length, 1))), id: \.self) { start in
                GridRow { chips(Array(options[start ..< min(start + length, options.count)])) }
            }
        }
    }

    private func chips(_ options: [Option]) -> some View {
        ForEach(options, id: \.self) { chip($0) }
    }

    private func chip(_ option: Option) -> some View {
        let isSelected = selected == option
        return Button { onSelect(option) } label: {
            Text(title(option))
                .type(.body2(.semibold), style: isSelected ? .custom(Color.onAccent) : .primaryOnSurface)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, .space12)
                .frame(maxWidth: .infinity, minHeight: .size44)
                .background(
                    RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                        .fill(isSelected ? Color.accent : Color.buttonFill)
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
