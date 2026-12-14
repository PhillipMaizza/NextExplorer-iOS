import DesignSystem
import Localization
import SwiftUI

public struct RegularPaneSaveButton: View {
    let title: String
    let isSaving: Bool
    let isEnabled: Bool
    let action: () -> Void

    public init(title: String, isSaving: Bool, isEnabled: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSaving = isSaving
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        HStack(spacing: .space8) {
            if isSaving {
                DSSpinner(size: .small)
            }
            Button(title, action: action)
                .buttonStyle(.regularDS(.primary))
                .keyboardShortcut(.defaultAction)
                .disabled(!isEnabled)
        }
    }
}

#Preview("Save button") {
    VStack(alignment: .trailing, spacing: .space16) {
        RegularPaneSaveButton(title: L10n.Common.save, isSaving: false, isEnabled: true) {}
        RegularPaneSaveButton(title: L10n.Common.save, isSaving: false, isEnabled: false) {}
        RegularPaneSaveButton(title: L10n.Common.save, isSaving: true, isEnabled: false) {}
    }
    .padding(.space24)
    .background(Color.regularCard)
}
