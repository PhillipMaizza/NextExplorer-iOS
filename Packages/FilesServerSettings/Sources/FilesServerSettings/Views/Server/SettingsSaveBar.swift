import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct SettingsSaveBar: View {
    let saveTitle: String
    var discardTitle = L10n.TrashSettings.discardButton
    let isSaving: Bool
    let isSaveEnabled: Bool
    let isDirty: Bool
    let onSave: () -> Void
    let onDiscard: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: .space8))
            : AnyLayout(HStackLayout(spacing: .space12))
    }

    var body: some View {
        layout {
            if isDirty || isSaving {
                Button(discardTitle, action: onDiscard)
                    .buttonStyle(.ds(.secondary, width: .full))
                    .disabled(isSaving)
                    .padding(.vertical, .space8)
            }
            DSSaveButton(
                saveTitle,
                isSaving: isSaving,
                isDirty: isDirty,
                isEnabled: isSaveEnabled,
                action: onSave
            )
            .padding(.vertical, .space8)
        }
        .padding(.horizontal, ServerSettingsMetrics.horizontalPadding)
        .padding(.bottom, .space8)
        .dsBottomBarBackground(isShown: isDirty || isSaving)
        .animation(DSMotion.stateFade, value: isDirty)
    }
}

extension View {
    func settingsSaveBar(_ bar: SettingsSaveBar) -> some View {
        safeAreaInset(edge: .bottom, spacing: .zero) { bar }
    }
}

#Preview("Unsaved changes") {
    Color.backgroundPrimary.settingsSaveBar(SettingsSaveBar(
        saveTitle: SampleName.saveChanges,
        isSaving: false,
        isSaveEnabled: true,
        isDirty: true,
        onSave: {},
        onDiscard: {}
    ))
}

#Preview("Nothing to save") {
    Color.backgroundPrimary.settingsSaveBar(SettingsSaveBar(
        saveTitle: SampleName.saveChanges,
        isSaving: false,
        isSaveEnabled: false,
        isDirty: false,
        onSave: {},
        onDiscard: {}
    ))
}

#Preview("Saving, dark") {
    Color.backgroundPrimary.settingsSaveBar(SettingsSaveBar(
        saveTitle: SampleName.saveChanges,
        isSaving: true,
        isSaveEnabled: false,
        isDirty: true,
        onSave: {},
        onDiscard: {}
    ))
    .preferredColorScheme(.dark)
}
