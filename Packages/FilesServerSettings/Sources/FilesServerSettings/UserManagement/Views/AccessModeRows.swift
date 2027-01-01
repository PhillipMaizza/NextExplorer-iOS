import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct AccessModeRows: View {
    @Binding var selection: ShareAccessMode

    var body: some View {
        VStack(spacing: .zero) {
            ForEach(ShareAccessMode.allCases, id: \.self) { mode in
                if mode != ShareAccessMode.allCases.first {
                    Divider()
                }
                row(mode)
            }
        }
        .padding(.horizontal, .space16)
        .dsCard(padding: .zero)
    }

    private func row(_ mode: ShareAccessMode) -> some View {
        Button { selection = mode } label: {
            HStack(spacing: .space12) {
                DSSelectionIndicator(isSelected: selection == mode, mark: .radio)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(mode.title).type(.body2(.regular), style: .primaryOnSurface)
                    Text(mode.hint).type(.body3(.regular), style: .secondary)
                }
                Spacer(minLength: .zero)
            }
            .padding(.vertical, .space16)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selection == mode ? [.isButton, .isSelected] : .isButton)
    }
}

private extension ShareAccessMode {
    var hint: String {
        switch self {
        case .readonly: L10n.CreateShare.accessCanDownloadHint
        case .readwrite: L10n.CreateShare.accessCanEditHint
        }
    }
}

#Preview {
    @Previewable @State var selection = ShareAccessMode.readwrite
    AccessModeRows(selection: $selection)
        .padding()
        .background(Color.backgroundPrimary)
}
