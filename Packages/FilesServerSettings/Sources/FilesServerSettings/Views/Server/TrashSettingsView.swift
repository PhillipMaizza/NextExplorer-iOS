import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

/// Admin editor for the trash and file versions, plus each volume's trash space, pushed from the
/// Settings admin section. Mirrors the web client's `SettingsTrash.vue`.
public struct TrashSettingsView: View {
    @Bindable var store: StoreOf<TrashSettingsFeature>

    public init(store: StoreOf<TrashSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        ServerSettingsPage(
            title: L10n.TrashSettings.navigationTitle,
            subtitle: L10n.TrashSettings.subtitle,
            unavailableMessage: L10n.TrashSettings.unavailable,
            form: store.state,
            onAppear: { store.send(.onAppear) }
        ) {
            trashCard
            versionsCard
            saveRow
            zonesSection
        }
    }

    // MARK: Trash

    @ViewBuilder
    private var trashCard: some View {
        Card(L10n.TrashSettings.trashHeader) {
            DSToggleRow(
                title: L10n.TrashSettings.enabled,
                subtitle: L10n.TrashSettings.enabledHelp,
                icon: IconKit.delete,
                isOn: $store.trashDraft.isEnabled.sending(\.trashEnabledChanged)
            )
        }
        Card(L10n.TrashSettings.retention) {
            SettingsNumberField(
                title: L10n.TrashSettings.retention,
                showsTitle: false,
                help: L10n.TrashSettings.retentionHelp,
                defaultValue: TrashSettings().retentionDays,
                text: $store.trashDraft.retentionText.sending(\.retentionChanged)
            )
        }
        Card(L10n.TrashSettings.maxPercent) {
            SettingsNumberField(
                title: L10n.TrashSettings.maxPercent,
                showsTitle: false,
                help: L10n.TrashSettings.maxPercentHelp,
                defaultValue: TrashSettings().maxPercent,
                text: $store.trashDraft.maxPercentText.sending(\.maxPercentChanged)
            )
        }
        Card(L10n.TrashSettings.maxSize) {
            SettingsNumberField(
                title: L10n.TrashSettings.maxSize,
                showsTitle: false,
                help: L10n.TrashSettings.maxSizeHelp,
                placeholder: L10n.TrashSettings.maxSizeNone,
                text: $store.trashDraft.maxSizeText.sending(\.maxSizeChanged),
                keyboard: .decimalPad
            )
        }
        if store.isTrashInvalid {
            DSNote(L10n.TrashSettings.trashInvalid, kind: .error)
        }
        Text(L10n.TrashSettings.environmentNote).type(.body3(.regular), style: .tertiary)
    }

    // MARK: Versions

    private var versionsCard: some View {
        Card(L10n.TrashSettings.versionsHeader) {
            Text(L10n.TrashSettings.versionsSubtitle).type(.body3(.regular), style: .secondary)
            DSToggleRow(
                title: L10n.TrashSettings.versionsEnabled,
                subtitle: L10n.TrashSettings.versionsEnabledHelp,
                icon: IconKit.time,
                isOn: $store.versionsDraft.isEnabled.sending(\.versionsEnabledChanged)
            )
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.fieldGroupSpacing) {
                SettingsNumberField(
                    title: L10n.TrashSettings.keepAllHours,
                    defaultValue: VersionsSettings().keepAllHours,
                    text: $store.versionsDraft.keepAllHoursText
                )
                SettingsNumberField(
                    title: L10n.TrashSettings.hourlyDays,
                    defaultValue: VersionsSettings().hourlyDays,
                    text: $store.versionsDraft.hourlyDaysText
                )
                SettingsNumberField(
                    title: L10n.TrashSettings.dailyDays,
                    defaultValue: VersionsSettings().dailyDays,
                    text: $store.versionsDraft.dailyDaysText
                )
                SettingsNumberField(
                    title: L10n.TrashSettings.maxPerFile,
                    defaultValue: VersionsSettings().maxPerFile,
                    text: $store.versionsDraft.maxPerFileText
                )
                SettingsNumberField(
                    title: L10n.TrashSettings.checkpointMinutes,
                    defaultValue: VersionsSettings().sessionCheckpointMinutes,
                    text: $store.versionsDraft.checkpointMinutesText
                )
            }
            .padding(.top, ServerSettingsMetrics.fieldGroupInset)
            Text(L10n.TrashSettings.tiersHelp).type(.body3(.regular), style: .tertiary)
            if store.isVersionsInvalid {
                DSNote(L10n.TrashSettings.versionsInvalid, kind: .error)
            }
            Text(L10n.TrashSettings.versionsEnvironmentNote).type(.body3(.regular), style: .tertiary)
            Text(L10n.TrashSettings.sharedSpace).type(.body3(.regular), style: .tertiary)
        }
    }

    private var saveRow: some View {
        VStack(spacing: ServerSettingsMetrics.rowSpacing) {
            DSSaveButton(
                L10n.TrashSettings.saveButton,
                isSaving: store.isSaving,
                isDirty: store.isDirty,
                isEnabled: store.isSaveEnabled
            ) {
                store.send(.saveButtonTapped)
            }
            if store.isDirty {
                Button(L10n.TrashSettings.discardButton) {
                    store.send(.discardButtonTapped)
                }
                .buttonStyle(.ds(.secondary, width: .full))
            }
        }
        .padding(.top, .space4)
        .formActionAlignment()
    }

    // MARK: Volumes

    private var zonesSection: some View {
        VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
            VStack(alignment: .leading, spacing: .space8) {
                DSFieldLabel(L10n.TrashSettings.zonesHeader)
                Text(L10n.TrashSettings.zonesSubtitle).type(.body3(.regular), style: .secondary)
            }
            if let zonesError = store.zonesError {
                DSNote(zonesError, kind: .error)
            }
            if store.zones.isEmpty, store.zonesPhase == .loaded {
                DSNote(L10n.TrashSettings.zonesEmpty, kind: .warning)
            }
            ForEach(store.zones) { zone in
                zoneCard(zone)
            }
            verificationSummary
            VStack(spacing: ServerSettingsMetrics.rowSpacing) {
                Button(L10n.TrashSettings.verify) {
                    store.send(.verifyButtonTapped)
                }
                .buttonStyle(.ds(.secondary, width: .full, isLoading: store.isVerifying))
                .disabled(store.zones.isEmpty)
                Button(L10n.TrashSettings.runMaintenance) {
                    store.send(.maintenanceButtonTapped)
                }
                .buttonStyle(.ds(.secondary, width: .full, isLoading: store.isMaintaining))
            }
            .formActionAlignment()
        }
    }

    @ViewBuilder
    private var verificationSummary: some View {
        if store.verification != nil {
            if store.totalViolations == 0 {
                DSNote(L10n.TrashSettings.verifyOk, kind: .warning)
            } else {
                DSNote(L10n.TrashSettings.verifyIssues(store.totalViolations), kind: .error)
            }
        }
    }

    private func zoneProblems(_ zone: TrashZone) -> some View {
        VStack(alignment: .leading, spacing: .space4) {
            Text(L10n.TrashSettings.lastPass(zone.lastPassLine))
                .type(.body3(.regular), style: .tertiary)
            if let violations = store.verification?.first(where: { $0.zoneID == zone.id })?.violations,
               !violations.isEmpty
            {
                DSNote(L10n.TrashSettings.zoneProblems(violations.count), kind: .error)
                ForEach(
                    Array(violations.filter { !$0.invariant.isEmpty }.enumerated()),
                    id: \.offset
                ) { _, violation in
                    DSNote(L10n.TrashSettings.violation(violation.invariant, violation.detail), kind: .error)
                }
            }
        }
    }

    @ViewBuilder
    private func zoneJournal(_ zone: TrashZone) -> some View {
        if !zone.events.isEmpty {
            VStack(alignment: .leading, spacing: .space8) {
                DSFieldLabel(L10n.TrashSettings.journalHeader)
                VStack(alignment: .leading, spacing: .space4) {
                    ForEach(zone.events) { event in
                        Text(TrashEventLabel.text(for: event)).type(.body3(.regular), style: .secondary)
                    }
                }
            }
        }
    }

    private func zoneCard(_ zone: TrashZone) -> some View {
        Card {
            VStack(alignment: .leading, spacing: .space4) {
                Text(zone.kind.label(name: zone.name, ownerName: zone.ownerName)).type(
                    .body2(.semibold),
                    style: .primaryOnSurface
                )
                Text(zone.stateLine)
                    .type(.body3(.regular), style: zone.isAvailable ? .secondary : .error)
            }
            VStack(alignment: .leading, spacing: .space8) {
                if zone.isAvailable {
                    DSUsageBar(fraction: zone.usedFraction)
                }
                VStack(alignment: .leading, spacing: .space4) {
                    if zone.isAvailable {
                        Text(L10n.TrashSettings.usage(ServerSettingsFormat.bytes(zone.heldBytes), zone.budgetLine))
                            .type(.body3(.regular), style: .secondary)
                    }
                    Text(L10n.TrashSettings.zoneItems(zone.itemCount, ServerSettingsFormat.bytes(zone.usedBytes)))
                        .type(.body3(.regular), style: .tertiary)
                    Text(L10n.TrashSettings.zoneVersions(
                        zone.versionCount,
                        ServerSettingsFormat.bytes(zone.versionBytes)
                    ))
                    .type(.body3(.regular), style: .tertiary)
                }
            }
            zoneProblems(zone)
            zoneJournal(zone)
        }
    }
}

/// A journal line in words. The server names events with words joined by dashes; one this
/// app has never heard of is shown as its own name.
enum TrashEventLabel {
    static func text(for event: TrashEvent) -> String {
        let name = event.itemName ?? ""
        switch event.kind {
        case "evicted": return L10n.TrashSettings.eventEvicted(name)
        case "adopted": return L10n.TrashSettings.eventAdopted(name)
        case "lost": return L10n.TrashSettings.eventLost(name)
        case "failed": return L10n.TrashSettings.eventFailed(name)
        case "breaker": return L10n.TrashSettings.eventBreaker
        case "forgotten": return L10n.TrashSettings.eventForgotten(name)
        case "version-evicted": return L10n.TrashSettings.eventVersionEvicted(name)
        case "version-failed": return L10n.TrashSettings.eventVersionFailed
        case "version-lost": return L10n.TrashSettings.eventVersionLost
        case "version-too-large": return L10n.TrashSettings.eventVersionTooLarge(name)
        case "versions-breaker": return L10n.TrashSettings.eventVersionsBreaker
        default: return event.kind
        }
    }
}

extension TrashSettingsFeature.State {
    static func preview(
        zones: [TrashZone] = [],
        verification: [TrashVerification]? = nil,
        retentionText: String? = nil
    ) -> Self {
        var state = TrashSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
        state.loadedTrash = TrashSettings()
        state.loadedVersions = VersionsSettings()
        state.trashDraft = .init(TrashSettings())
        state.versionsDraft = .init(VersionsSettings())
        if let retentionText {
            state.trashDraft.retentionText = retentionText
        }
        state.zones = zones
        state.zonesPhase = .loaded
        state.verification = verification
        state.phase = .loaded
        return state
    }
}

enum PreviewZones {
    static let available = TrashZone(
        id: "z1", name: SampleName.photos, itemCount: 3, usedBytes: 120_000_000, versionCount: 5,
        versionBytes: 30_000_000,
        budgetBytes: 1_000_000_000, lastPass: TrashPass(at: "2026-11-11T07:00:00.000Z", purged: 2),
        events: [TrashEvent(id: "1", kind: "evicted", itemName: "holiday.mov")]
    )
    static let missing = TrashZone(
        id: "z2",
        kind: .personal,
        name: "alice",
        isAvailable: false,
        reason: .missing,
        itemCount: 1,
        usedBytes: 4_000
    )
}

@MainActor
private func trashPreview(
    _ state: TrashSettingsFeature.State,
    failing: Bool = false,
    settings: SystemSettings? = nil
) -> some View {
    let zones = state.zones
    return NavigationStack {
        TrashSettingsView(store: Store(initialState: state) { TrashSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in
                if failing {
                    throw FilesClientError.offline
                }
                return settings ?? SystemSettings(trash: TrashSettings(), versions: VersionsSettings())
            }
            $0.filesClient.fetchTrashZones = { _ in zones }
        })
    }
}

#Preview("Volumes") {
    trashPreview(.preview(zones: [PreviewZones.available, PreviewZones.missing]))
}

#Preview("Verification found problems") {
    trashPreview(.preview(
        zones: [PreviewZones.available],
        verification: [TrashVerification(zoneID: "z1", violations: [.init(invariant: "I1", detail: "content missing")])]
    ))
}

#Preview("Invalid input") {
    trashPreview(.preview(zones: [PreviewZones.available], retentionText: "0"))
}

#Preview("No volumes") {
    trashPreview(.preview())
}

#Preview("Failed") {
    var state = TrashSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.phase = .failed(ServerSettingsPreview.errorMessage)
    return trashPreview(state, failing: true)
}

#Preview("Not an admin") {
    var state = TrashSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.phase = .unavailable
    return trashPreview(state, settings: SystemSettings())
}
