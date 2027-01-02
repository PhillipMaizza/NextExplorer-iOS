import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct ActivityRecordingPage: View {
    @Bindable var store: StoreOf<ActivityLogFeature>
    @Environment(\.locale) private var locale

    var body: some View {
        ServerSettingsPage(
            title: L10n.ActivityLog.enabled,
            subtitle: L10n.ActivityLog.subtitle,
            unavailableMessage: L10n.ActivityLog.unavailable,
            isUnavailable: store.isUnavailable,
            errorMessage: nil,
            isLoadingFirstTime: false,
            isBusy: store.isSavingSettings,
            onAppear: {}
        ) {
            settingsCard
        }
        .settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.ActivityLog.saveButton,
            isSaving: store.isSavingSettings,
            isSaveEnabled: store.isSaveSettingsEnabled,
            isDirty: store.isSettingsDirty,
            failure: store.settingsError.map(SettingsFailure.save),
            onSave: { store.send(.saveSettingsButtonTapped) },
            onDiscard: { store.send(.discardSettingsButtonTapped) }
        ))
    }

    @ViewBuilder
    private var settingsCard: some View {
        Card {
            DSToggleRow(
                title: L10n.ActivityLog.enabled,
                subtitle: L10n.ActivityLog.enabledHelp,
                icon: IconKit.time,
                isOn: $store.draft.isEnabled.sending(\.enabledChanged)
            )
        }
        Card(SettingsUnit.days.labelled(L10n.ActivityLog.retention, locale: locale)) {
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.rowSpacing) {
                DSTextField(
                    L10n.ActivityLog.retention,
                    text: $store.draft.retentionText.sending(\.retentionChanged),
                    prompt: Text(String(ActivitySettings.defaultRetentionDays)),
                    error: store.isRetentionValid ? nil : L10n.ActivityLog.retentionInvalid
                )
                .keyboardType(.numberPad)
                .environment(\.hasOuterFieldLabel, true)
                Text(L10n.Common.defaultValue(String(ActivitySettings.defaultRetentionDays)))
                    .type(.body3(.regular), style: .tertiary)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ActivityRecordingPage(store: Store(
            initialState: ActivityLogFeature.State(serverURL: ServerSettingsPreview.serverURL)
        ) {
            ActivityLogFeature()
        })
    }
}
