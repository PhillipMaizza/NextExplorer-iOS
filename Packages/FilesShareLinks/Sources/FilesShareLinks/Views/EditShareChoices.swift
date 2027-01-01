#if os(iOS)
    import CoreModels
    import DesignSystem
    import SwiftUI

    private enum Constants {
        static let tileSpacing: CGFloat = .space12
        static let tilePadding: CGFloat = .space16
        static let tileContentSpacing: CGFloat = .space4
        static let selectedFillOpacity: Double = .opacityWash
        static let glyphHeight: CGFloat = .size16
        static let glyphColumn: CGFloat = .size24
    }

    /// One pick out of a few described options: rows with a check on iPhone, side by side tiles
    /// where the sheet is wide enough to compare them at a glance.
    struct EditShareChoices<Option: Hashable>: View {
        let options: [Option]
        let selection: Option
        let title: (Option) -> String
        let hint: (Option) -> String
        let icon: (Option) -> Image
        let onSelect: (Option) -> Void

        @Environment(\.screen) private var screen

        var body: some View {
            if screen.isRegular {
                HStack(spacing: Constants.tileSpacing) {
                    ForEach(options, id: \.self) { option in
                        EditShareChoiceTile(
                            title: title(option),
                            hint: hint(option),
                            icon: icon(option),
                            isSelected: option == selection,
                            action: { onSelect(option) }
                        )
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .clearRow()
            } else {
                ForEach(options, id: \.self) { option in
                    DSRadioRow(
                        title: title(option),
                        subtitle: hint(option),
                        icon: icon(option),
                        verticalPadding: .space4,
                        isSelected: option == selection,
                        action: { onSelect(option) }
                    )
                }
            }
        }
    }

    /// A described option as a card: glyph and check on top, title and what it means below.
    private struct EditShareChoiceTile: View {
        let title: String
        let hint: String
        let icon: Image
        let isSelected: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                VStack(alignment: .leading, spacing: Constants.tileContentSpacing) {
                    HStack {
                        icon
                            .resizable()
                            .scaledToFit()
                            .frame(width: Constants.glyphColumn, height: Constants.glyphHeight)
                            .foregroundStyle(isSelected ? Color.accentText : Color.tertiaryText)
                        Spacer(minLength: .space8)
                        DSSelectionIndicator(isSelected: isSelected, mark: .radio)
                    }
                    Text(title).type(.body2(.semibold), style: .primaryOnSurface)
                    Text(hint).type(.body3(.regular), style: .secondary)
                }
                .padding(Constants.tilePadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(
                    RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
                        .fill(
                            isSelected
                                ? Color.accent.opacity(Constants.selectedFillOpacity)
                                : Color.backgroundSecondary
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
                        .strokeBorder(isSelected ? Color.accent : Color.clear, lineWidth: .borderWidthFocused)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .animation(DSMotion.stateFade, value: isSelected)
            .hapticFeedback(.selection, trigger: isSelected)
        }
    }

    private struct ChoicesPreview: View {
        @State private var mode = ShareAccessChoice.canEdit

        var body: some View {
            DSGroupedList {
                Section {
                    EditShareChoices(
                        options: ShareAccessChoice.allCases,
                        selection: mode,
                        title: \.title,
                        hint: { $0.hint(isDirectory: true) },
                        icon: \.icon,
                        onSelect: { mode = $0 }
                    )
                }
            }
            .sharedSheetList()
        }
    }

    #Preview("Rows") {
        ChoicesPreview()
    }

    #Preview("Tiles, dark") {
        ChoicesPreview()
            .environment(\.screen, .padLandscape)
            .preferredColorScheme(.dark)
    }

    #Preview("Rows, large type") {
        ChoicesPreview()
            .dynamicTypeSize(.accessibility2)
    }
#endif
