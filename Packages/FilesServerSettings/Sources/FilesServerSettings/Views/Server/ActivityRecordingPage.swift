import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct ActivityRecordingPage: View {
    @Bindable var store: StoreOf<ActivityLogFeature>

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
            errorMessage: store.settingsError,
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
        Card(L10n.ActivityLog.retention) {
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.rowSpacing) {
                DSTextField(
                    L10n.ActivityLog.retention,
                    text: $store.draft.retentionText.sending(\.retentionChanged),
                    prompt: Text(String(ActivitySettings.defaultRetentionDays))
                )
                .keyboardType(.numberPad)
                .environment(\.hasOuterFieldLabel, true)
                Text(L10n.Common.defaultValue(String(ActivitySettings.defaultRetentionDays)))
                    .type(.body3(.regular), style: .tertiary)
                if !store.isRetentionValid {
                    DSNote(L10n.ActivityLog.retentionInvalid, kind: .error)
                }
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
