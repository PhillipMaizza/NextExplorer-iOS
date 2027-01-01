#if os(iOS)
    import DesignSystem
    import SwiftUI

    struct ExpiryPresetChips: View {
        let selected: EditShareFeature.ExpiryPreset
        let onSelect: (EditShareFeature.ExpiryPreset) -> Void

        var body: some View {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: .space8) {
                    ForEach(EditShareFeature.ExpiryPreset.allCases, id: \.self) { chip($0) }
                }
            }
            .scrollClipDisabled()
        }

        private func chip(_ preset: EditShareFeature.ExpiryPreset) -> some View {
            let isSelected = selected == preset
            return Button { onSelect(preset) } label: {
                Text(preset.title)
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
            .hapticFeedback(.selection, trigger: isSelected)
        }
    }

    #Preview {
        ExpiryPresetChips(selected: .month) { _ in }
            .padding()
            .background(Color.backgroundSecondary)
    }
#endif
