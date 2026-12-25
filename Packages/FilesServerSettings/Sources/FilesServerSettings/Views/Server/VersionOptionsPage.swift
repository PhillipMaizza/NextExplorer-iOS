import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct VersionOptionsPage: View {
    @Bindable var store: StoreOf<TrashSettingsFeature>

    var body: some View {
        ServerSettingsPage(
            title: L10n.TrashSettings.versionsHeader,
            subtitle: TrashSettingsHelp.versions,
            unavailableMessage: L10n.TrashSettings.unavailable,
            form: store.state,
            onAppear: {}
        ) {
            Card {
                DSToggleRow(
                    title: L10n.TrashSettings.versionsEnabled,
                    icon: IconKit.time,
                    isOn: $store.versionsDraft.isEnabled.sending(\.versionsEnabledChanged)
                )
            }
            limitsCard
            TrashDraftProblems(isTrashInvalid: store.isTrashInvalid, isVersionsInvalid: store.isVersionsInvalid)
        }
        .trashSaveBar(store)
    }

    private var limitsCard: some View {
        Card {
            limitRow(
                L10n.TrashSettings.keepAllHours,
                store.versionsDraft.keepAllHoursText,
                .keepAllHours,
                VersionsSettings.keepAllHoursRange
            )
            Divider()
            limitRow(
                L10n.TrashSettings.hourlyDays,
                store.versionsDraft.hourlyDaysText,
                .hourlyDays,
                VersionsSettings.hourlyDaysRange
            )
            Divider()
            limitRow(
                L10n.TrashSettings.dailyDays,
                store.versionsDraft.dailyDaysText,
                .dailyDays,
                VersionsSettings.dailyDaysRange
            )
            Divider()
            limitRow(
                L10n.TrashSettings.maxPerFile,
                store.versionsDraft.maxPerFileText,
                .maxPerFile,
                VersionsSettings.maxPerFileRange
            )
            Divider()
            limitRow(
                L10n.TrashSettings.checkpointMinutes,
                store.versionsDraft.checkpointMinutesText,
                .checkpointMinutes,
                VersionsSettings.sessionCheckpointMinutesRange
            )
        }
    }

    private func limitRow(
        _ title: String,
        _ text: String,
        _ field: TrashSettingsFeature.VersionField,
        _ range: ClosedRange<Int>
    ) -> some View {
        SettingsStepperRow(title: title, range: range, value: Int(text) ?? range.lowerBound) {
            store.send(.versionFieldChanged(field, String($0)))
        }
    }
}

#Preview {
    NavigationStack {
        VersionOptionsPage(store: Store(initialState: .preview()) { TrashSettingsFeature() })
    }
}
