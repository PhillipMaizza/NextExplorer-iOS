import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let sizeWidth: CGFloat = .size96
    static let columnSpacing: CGFloat = .space24
}

struct RegularTrashSettingsPane: View {
    @Bindable var store: StoreOf<TrashSettingsFeature>

    var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.TrashSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading && store.loadedTrash == nil,
            onAppear: { store.send(.onAppear) }
        ) {
            if let error = store.errorMessage {
                DSNote(error, kind: .error)
            }
            FormColumns(spacing: Metrics.columnSpacing) {
                VStack(alignment: .leading, spacing: .space24) {
                    trashGroup
                    zonesGroup
                }
            } trailing: {
                versionsGroup
            }
            .disabled(store.isSaving)
        }
    }

    private var trashGroup: some View {
        VStack(alignment: .leading, spacing: .space8) {
            FormGroup(L10n.TrashSettings.trashHeader) {
                toggleRow(
                    L10n.TrashSettings.enabled,
                    help: L10n.TrashSettings.enabledHelp,
                    isOn: $store.trashDraft.isEnabled.sending(\.trashEnabledChanged)
                )
                stepperRow(
                    L10n.TrashSettings.retention,
                    help: L10n.TrashSettings.retentionHelp,
                    text: store.trashDraft.retentionText,
                    range: TrashSettings.retentionRange
                ) { store.send(.retentionChanged($0)) }
                stepperRow(
                    L10n.TrashSettings.maxPercent,
                    help: L10n.TrashSettings.maxPercentHelp,
                    text: store.trashDraft.maxPercentText,
                    range: TrashSettings.maxPercentRange
                ) { store.send(.maxPercentChanged($0)) }
                FormRow {
                    InfoLabel(L10n.TrashSettings.maxSize, info: L10n.TrashSettings.maxSizeHelp)
                } control: {
                    DSTextField(
                        L10n.TrashSettings.maxSize,
                        text: $store.trashDraft.maxSizeText.sending(\.maxSizeChanged),
                        prompt: L10n.TrashSettings.maxSizeNone
                    )
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: Metrics.sizeWidth)
                }
            }
            if store.isTrashInvalid {
                DSNote(L10n.TrashSettings.trashInvalid, kind: .error)
            }
        }
    }

    private var versionsGroup: some View {
        VStack(alignment: .leading, spacing: .space8) {
            FormGroup(
                L10n.TrashSettings.versionsHeader,
                info: [L10n.TrashSettings.versionsSubtitle]
            ) {
                toggleRow(
                    L10n.TrashSettings.versionsEnabled,
                    help: L10n.TrashSettings.versionsEnabledHelp,
                    isOn: $store.versionsDraft.isEnabled.sending(\.versionsEnabledChanged)
                )
                versionRow(
                    L10n.TrashSettings.keepAllHours,
                    \.keepAllHoursText,
                    .keepAllHours,
                    VersionsSettings.keepAllHoursRange
                )
                versionRow(
                    L10n.TrashSettings.hourlyDays,
                    \.hourlyDaysText,
                    .hourlyDays,
                    VersionsSettings.hourlyDaysRange
                )
                versionRow(
                    L10n.TrashSettings.dailyDays,
                    \.dailyDaysText,
                    .dailyDays,
                    VersionsSettings.dailyDaysRange
                )
                versionRow(
                    L10n.TrashSettings.maxPerFile,
                    \.maxPerFileText,
                    .maxPerFile,
                    VersionsSettings.maxPerFileRange
                )
                versionRow(
                    L10n.TrashSettings.checkpointMinutes,
                    \.checkpointMinutesText,
                    .checkpointMinutes,
                    VersionsSettings.sessionCheckpointMinutesRange
                )
            }
            if store.isVersionsInvalid {
                DSNote(L10n.TrashSettings.versionsInvalid, kind: .error)
            }
            FormFootnote(L10n.TrashSettings.tiersHelp, L10n.TrashSettings.sharedSpace)
        }
    }

    private var zonesGroup: some View {
        VStack(alignment: .leading, spacing: .space8) {
            FormGroup(L10n.TrashSettings.zonesHeader, info: [L10n.TrashSettings.zonesSubtitle]) {
                if store.zones.isEmpty, store.zonesPhase == .loaded {
                    FormRow {
                        Text(L10n.TrashSettings.zonesEmpty).foregroundStyle(Color.regularChromeSecondary)
                    } control: {
                        EmptyView()
                    }
                } else if store.zones.isEmpty, store.zonesPhase == .loading {
                    FormRow {
                        DSSpinner(size: .small)
                    } control: {
                        EmptyView()
                    }
                }
                ForEach(store.zones) { zone in
                    RegularTrashZoneRow(
                        zone: zone,
                        problems: store.verification?.first { $0.zoneID == zone.id }?.violationCount ?? 0
                    )
                }
            }
            if let zonesError = store.zonesError {
                DSNote(zonesError, kind: .error)
            }
            if !store.zones.isEmpty {
                HStack(spacing: .space8) {
                    Button(L10n.TrashSettings.verify) { store.send(.verifyTapped) }
                        .buttonStyle(.regularDS(.secondary, size: .small))
                        .disabled(store.isVerifying)
                    if store.isVerifying {
                        DSSpinner(size: .small)
                    } else if store.verification != nil {
                        verificationSummary
                    }
                }
                .padding(.top, .space4)
            }
        }
    }

    @ViewBuilder
    private var verificationSummary: some View {
        if store.totalViolations == 0 {
            Text(L10n.TrashSettings.verifyOk).type(.body3(.regular), style: .secondary)
        } else {
            DSNote(L10n.TrashSettings.verifyIssues(store.totalViolations), kind: .error)
        }
    }

    private func toggleRow(_ title: String, help: String, isOn: Binding<Bool>) -> some View {
        RegularSwitchRow(title: title, isOn: isOn) { InfoLabel(title, info: help) }
    }

    private func stepperRow(
        _ title: String,
        help: String? = nil,
        text: String,
        range: ClosedRange<Int>,
        onChange: @escaping (String) -> Void
    ) -> some View {
        RegularStepperRow(
            title: title,
            value: Int(text) ?? range.lowerBound,
            range: range,
            onChange: { onChange(String($0)) },
            label: {
                if let help {
                    InfoLabel(title, info: help)
                } else {
                    Text(title)
                }
            }
        )
    }

    private func versionRow(
        _ title: String,
        _ keyPath: KeyPath<TrashSettingsFeature.VersionsDraft, String>,
        _ field: TrashSettingsFeature.VersionField,
        _ range: ClosedRange<Int>
    ) -> some View {
        stepperRow(title, text: store.versionsDraft[keyPath: keyPath], range: range) {
            store.send(.versionFieldChanged(field, $0))
        }
    }
}

struct RegularTrashSettingsTools: View {
    let store: StoreOf<TrashSettingsFeature>

    var body: some View {
        HStack(spacing: .space8) {
            if store.isMaintaining {
                DSSpinner(size: .small)
            }
            Button(L10n.TrashSettings.runMaintenance) { store.send(.maintenanceTapped) }
                .buttonStyle(.regularDS(.secondary))
                .disabled(store.isMaintaining || store.zones.isEmpty)
            RegularPaneSaveButton(
                title: L10n.TrashSettings.saveButton,
                isSaving: store.isSaving,
                isEnabled: store.isSaveEnabled
            ) { store.send(.saveTapped) }
        }
    }
}

@MainActor
private func trashPanePreview(_ state: TrashSettingsFeature.State) -> some View {
    let store = Store(initialState: state) {
        EmptyReducer<TrashSettingsFeature.State, TrashSettingsFeature.Action>()
    }
    return PaneCard(title: L10n.TrashSettings.navigationTitle, subtitle: nil) {
        RegularTrashSettingsPane(store: store)
    } tools: {
        RegularTrashSettingsTools(store: store)
    }
    .previewCanvas(.settingsWindow)
    .background(Color.regularChrome)
}

#Preview("Volumes") {
    trashPanePreview(.preview(zones: [PreviewZones.available, PreviewZones.missing]))
}

#Preview("Verified with problems") {
    trashPanePreview(.preview(
        zones: [PreviewZones.available, PreviewZones.missing],
        verification: [TrashVerification(
            zoneID: PreviewZones.available.id,
            violations: [.init(invariant: "count", detail: "2 items without a record")]
        )]
    ))
}

#Preview("No volumes, invalid") {
    trashPanePreview(.preview(retentionText: "0"))
}
