import CoreModels
import DesignSystem
import SwiftUI

/// The Save button of an admin form, with a Discard button beside it while there are unsaved
/// changes.
struct SettingsSaveRow: View {
    let saveTitle: String
    let discardTitle: String
    let isSaving: Bool
    let isSaveEnabled: Bool
    let isDirty: Bool
    let onSave: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        HStack(spacing: .space8) {
            DSSaveButton(
                saveTitle,
                isSaving: isSaving,
                isDirty: isDirty,
                isEnabled: isSaveEnabled,
                action: onSave
            )
            if isDirty {
                Button(discardTitle, action: onDiscard)
                    .buttonStyle(.ds(.secondary, width: .full))
            }
        }
        .padding(.top, .space4)
        .formActionAlignment()
    }
}

#Preview("Unsaved changes") {
    SettingsSaveRow(
        saveTitle: SampleName.saveChanges,
        discardTitle: "Discard",
        isSaving: false,
        isSaveEnabled: true,
        isDirty: true,
        onSave: {},
        onDiscard: {}
    )
    .padding()
}

#Preview("Nothing to save") {
    SettingsSaveRow(
        saveTitle: SampleName.saveChanges,
        discardTitle: "Discard",
        isSaving: false,
        isSaveEnabled: false,
        isDirty: false,
        onSave: {},
        onDiscard: {}
    )
    .padding()
}

#Preview("Saving") {
    SettingsSaveRow(
        saveTitle: SampleName.saveChanges,
        discardTitle: "Discard",
        isSaving: true,
        isSaveEnabled: false,
        isDirty: true,
        onSave: {},
        onDiscard: {}
    )
    .padding()
}
