import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let sizeWidth: CGFloat = .size96
}

struct TrashOptionsPage: View {
    @Bindable var store: StoreOf<TrashSettingsFeature>

    var body: some View {
        ServerSettingsPage(
            title: L10n.TrashSettings.trashHeader,
            subtitle: TrashSettingsHelp.trash,
            unavailableMessage: L10n.TrashSettings.unavailable,
            form: store.state,
            onAppear: {}
        ) {
            Card {
                DSToggleRow(
                    title: L10n.TrashSettings.enabled,
                    icon: IconKit.delete,
                    isOn: $store.trashDraft.isEnabled.sending(\.trashEnabledChanged)
                )
            }
            limitsCard
            TrashDraftProblems(isTrashInvalid: store.isTrashInvalid, isVersionsInvalid: store.isVersionsInvalid)
        }
        .trashSaveBar(store)
    }

    private var limitsCard: some View {
        Card {
            SettingsStepperRow(
                title: L10n.TrashSettings.retention,
                range: TrashSettings.retentionRange,
                value: Int(store.trashDraft.retentionText) ?? TrashSettings.retentionRange.lowerBound
            ) { store.send(.retentionChanged(String($0))) }
            Divider()
            SettingsStepperRow(
                title: L10n.TrashSettings.maxPercent,
                range: TrashSettings.maxPercentRange,
                value: Int(store.trashDraft.maxPercentText) ?? TrashSettings.maxPercentRange.lowerBound
            ) { store.send(.maxPercentChanged(String($0))) }
            Divider()
            DSTitleValueStack {
                Text(L10n.TrashSettings.maxSize).type(.body2(.regular), style: .primaryOnSurface)
            } value: {
                DSTextField(
                    L10n.TrashSettings.maxSize,
                    text: $store.trashDraft.maxSizeText.sending(\.maxSizeChanged),
                    prompt: Text(L10n.TrashSettings.maxSizeNone)
                )
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .environment(\.hasOuterFieldLabel, true)
                .frame(width: Metrics.sizeWidth)
            }
        }
    }
}

struct TrashDraftProblems: View {
    let isTrashInvalid: Bool
    let isVersionsInvalid: Bool

    var body: some View {
        if isTrashInvalid {
            DSNote(L10n.TrashSettings.trashInvalid, kind: .error)
        }
        if isVersionsInvalid {
            DSNote(L10n.TrashSettings.versionsInvalid, kind: .error)
        }
    }
}

extension View {
    func trashSaveBar(_ store: StoreOf<TrashSettingsFeature>) -> some View {
        settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.TrashSettings.saveButton,
            isSaving: store.isSaving,
            isSaveEnabled: store.isSaveEnabled,
            isDirty: store.isDirty,
            errorMessage: store.errorMessage,
            onSave: { store.send(.saveButtonTapped) },
            onDiscard: { store.send(.discardButtonTapped) }
        ))
    }
}

#Preview {
    NavigationStack {
        TrashOptionsPage(store: Store(initialState: .preview()) { TrashSettingsFeature() })
    }
}

#Preview("Invalid input") {
    NavigationStack {
        TrashOptionsPage(store: Store(initialState: .preview(retentionText: "0")) { TrashSettingsFeature() })
    }
}
