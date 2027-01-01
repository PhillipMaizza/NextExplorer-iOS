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
                DSRadioRow(title: mode.title, subtitle: mode.hint, isSelected: selection == mode) {
                    selection = mode
                }
            }
        }
        .padding(.horizontal, .space16)
        .dsCard(padding: .zero)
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
