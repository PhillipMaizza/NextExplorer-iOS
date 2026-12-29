import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let sizeWidth: CGFloat = .size96
    static let invalidSizeWidth: CGFloat = 240
    static let columnSpacing: CGFloat = .space24
}

public struct RegularTrashSettingsPane: View {
    @Bindable var store: StoreOf<TrashSettingsFeature>
    @Environment(\.locale) private var locale

    public init(store: StoreOf<TrashSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.TrashSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.isLoadingFirstTime,
            onAppear: { store.send(.onAppear) }
        ) {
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
                    L10n.TrashSettings.keepDeletedFor,
                    unit: .days,
                    help: L10n.TrashSettings.retentionHelp,
                    text: store.trashDraft.retentionText,
                    range: TrashSettings.retentionRange
                ) { store.send(.retentionChanged($0)) }
                stepperRow(
                    L10n.TrashSettings.maxPercent,
                    unit: .percent,
                    help: L10n.TrashSettings.maxPercentHelp,
                    text: store.trashDraft.maxPercentText,
                    range: TrashSettings.maxPercentRange
                ) { store.send(.maxPercentChanged($0)) }
                FormRow {
                    InfoLabel(
                        SettingsUnit.gigabytes.labelled(L10n.TrashSettings.maxSize, locale: locale),
                        info: L10n.TrashSettings.maxSizeHelp
                    )
                } control: {
                    DSTextField(
                        L10n.TrashSettings.maxSize,
                        text: $store.trashDraft.maxSizeText.sending(\.maxSizeChanged),
                        prompt: Text(L10n.TrashSettings.maxSizeNone),
                        error: store.isTrashInvalid ? L10n.TrashSettings.maxSizeInvalid : nil
                    )
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: store.isTrashInvalid ? Metrics.invalidSizeWidth : Metrics.sizeWidth)
                }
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
                    unit: .hours,
                    \.keepAllHoursText,
                    .keepAllHours,
                    VersionsSettings.keepAllHoursRange
                )
                versionRow(
                    L10n.TrashSettings.hourlyDays,
                    unit: .days,
                    \.hourlyDaysText,
                    .hourlyDays,
                    VersionsSettings.hourlyDaysRange
                )
                versionRow(
                    L10n.TrashSettings.dailyDays,
                    unit: .days,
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
                    unit: .minutes,
                    \.checkpointMinutesText,
                    .checkpointMinutes,
                    VersionsSettings.sessionCheckpointMinutesRange
                )
            }
            FormFootnote(L10n.TrashSettings.tiersPlain, L10n.TrashSettings.sharedSpace)
        }
    }

    private var zonesGroup: some View {
        VStack(alignment: .leading, spacing: .space8) {
            FormGroup(L10n.TrashSettings.zonesHeader, info: [L10n.TrashSettings.zonesSubtitle]) {
                if store.zones.isEmpty, store.zonesPhase == .loaded {
                    FormRow {
                        Text(L10n.TrashSettings.zonesEmpty).foregroundStyle(Color.secondaryDS)
                    } control: {
                        EmptyView()
                    }
                } else if store.zones.isEmpty, store.zonesPhase == .loading {
                    ForEach(ServerSettingsPlaceholder.zones) { zone in
                        RegularTrashZoneRow(zone: zone, problems: 0)
                            .skeletonRow(isFirst: zone.id == ServerSettingsPlaceholder.zones.first?.id)
                    }
                }
                ForEach(store.zones) { zone in
                    RegularTrashZoneRow(
                        zone: zone,
                        problems: store.state.violations(in: zone).count
                    )
                }
            }
            if let zonesError = store.zonesError {
                DSNote(zonesError, kind: .error)
            }
            if !store.zones.isEmpty {
                HStack(spacing: .space8) {
                    Button(L10n.TrashSettings.verify) { store.send(.verifyButtonTapped) }
                        .buttonStyle(.ds(.secondary, size: .small))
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
        unit: SettingsUnit? = nil,
        help: String? = nil,
        text: String,
        range: ClosedRange<Int>,
        onChange: @escaping (String) -> Void
    ) -> some View {
        let value = Int(text) ?? range.lowerBound
        return RegularStepperRow(
            title: title,
            value: value,
            range: range,
            unit: unit?.text(for: value, locale: locale) ?? "",
            error: range.contains(value) ? nil : SettingsUnit.limits(range, unit, locale: locale),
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
        unit: SettingsUnit? = nil,
        _ keyPath: KeyPath<TrashSettingsFeature.VersionsDraft, String>,
        _ field: TrashSettingsFeature.VersionField,
        _ range: ClosedRange<Int>
    ) -> some View {
        stepperRow(title, unit: unit, text: store.versionsDraft[keyPath: keyPath], range: range) {
            store.send(.versionFieldChanged(field, $0))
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
