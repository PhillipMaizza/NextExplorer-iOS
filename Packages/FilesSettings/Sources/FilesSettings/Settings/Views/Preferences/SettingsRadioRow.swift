import DesignSystem
import SwiftUI

struct SettingsRadioRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).type(.body2(.regular), style: .primaryOnSurface)
                Spacer()
                DSSelectionIndicator(isSelected: isSelected)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    List {
        SettingsRadioRow(title: "Immediately", isSelected: true) {}
        SettingsRadioRow(title: "After 1 minute", isSelected: false) {}
    }
}
