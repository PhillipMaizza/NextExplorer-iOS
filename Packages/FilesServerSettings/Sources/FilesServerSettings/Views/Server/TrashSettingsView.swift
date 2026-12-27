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
            subtitle: TrashSettingsHelp.overview,
            unavailableMessage: L10n.TrashSettings.unavailable,
            form: store.state,
            onAppear: { store.send(.onAppear) }
        ) {
            TrashDraftProblems(isTrashInvalid: store.isTrashInvalid, isVersionsInvalid: store.isVersionsInvalid)
            optionRows
            zonesSection
        }
        .trashSaveBar(store)
    }

    private var optionRows: some View {
        DividedCardList(
            items: TrashOption.options(trash: store.loadedTrash, versions: store.loadedVersions),
            dividerInset: TrashOptionRow.textInset
        ) { option in
            NavigationLink {
                switch option {
                case .trash: TrashOptionsPage(store: store)
                case .versions: VersionOptionsPage(store: store)
                }
            } label: {
                TrashOptionRow(option: option)
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }

    private var zonesSection: some View {
        VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
            VStack(alignment: .leading, spacing: .space8) {
                DSFieldLabel(L10n.TrashSettings.zonesHeader).cardTitleEdge()
                if !store.zones.isEmpty {
                    zoneRows(store.zonesByUrgency)
                } else if store.zonesPhase == .loading {
                    zoneRows(ServerSettingsPlaceholder.zones).skeletonPage()
                }
            }
            if let zonesError = store.zonesError {
                DSNote(zonesError, kind: .error)
            }
            if store.zones.isEmpty, store.zonesPhase == .loaded {
                DSNote(L10n.TrashSettings.zonesEmpty, kind: .info)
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

    private func zoneRows(_ zones: [TrashZone]) -> some View {
        DividedCardList(items: zones, dividerInset: .zero) { zone in
            NavigationLink {
                TrashZonePage(zone: zone, violations: store.state.violations(in: zone))
            } label: {
                TrashZoneRow(zone: zone, problems: store.state.violations(in: zone).count)
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }

    @ViewBuilder
    private var verificationSummary: some View {
        if store.verification != nil {
            if store.totalViolations == 0 {
                DSNote(L10n.TrashSettings.verifyOk, kind: .success)
            } else {
                DSNote(L10n.TrashSettings.verifyIssues(store.totalViolations), kind: .error)
            }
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
