import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct TrashZonePage: View {
    let zone: TrashZone
    let violations: [TrashVerification.Violation]

    var body: some View {
        ServerSettingsPage(
            title: zone.kind.label(name: zone.name, ownerName: zone.ownerName),
            subtitle: L10n.TrashSettings.zonesSubtitle,
            unavailableMessage: L10n.TrashSettings.unavailable,
            isUnavailable: false,
            errorMessage: nil,
            isLoadingFirstTime: false,
            onAppear: {}
        ) {
            stateCard
            if !violations.isEmpty {
                problemNotes
            }
            if !zone.events.isEmpty {
                journal
            }
        }
    }

    private var stateCard: some View {
        Card {
            VStack(alignment: .leading, spacing: .space8) {
                Text(zone.stateLine)
                    .type(.body2(.semibold), style: zone.isAvailable ? .primaryOnSurface : .error)
                TrashZoneUsage(zone: zone)
            }
            Divider()
            Text(L10n.TrashSettings.zoneItems(zone.itemCount, ServerSettingsFormat.bytes(zone.usedBytes)))
                .type(.body2(.regular), style: .primaryOnSurface)
            Divider()
            Text(L10n.TrashSettings.zoneVersions(zone.versionCount, ServerSettingsFormat.bytes(zone.versionBytes)))
                .type(.body2(.regular), style: .primaryOnSurface)
            Divider()
            Text(L10n.TrashSettings.lastPass(zone.lastPassLine))
                .type(.body2(.regular), style: .primaryOnSurface)
        }
    }

    private var problemNotes: some View {
        VStack(alignment: .leading, spacing: .space8) {
            DSNote(L10n.TrashSettings.zoneProblems(violations.count), kind: .error)
            ForEach(Array(violations.filter { !$0.invariant.isEmpty }.enumerated()), id: \.offset) { _, violation in
                DSNote(L10n.TrashSettings.violation(violation.invariant, violation.detail), kind: .error)
            }
        }
    }

    private var journal: some View {
        VStack(alignment: .leading, spacing: .space8) {
            DSFieldLabel(L10n.TrashSettings.journalHeader)
            DividedCardList(items: zone.events, dividerInset: .zero) { event in
                Text(TrashEventLabel.text(for: event))
                    .type(.body2(.regular), style: .primaryOnSurface)
                    .padding(.vertical, .space12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

#Preview("Problems and journal") {
    NavigationStack {
        TrashZonePage(
            zone: PreviewZones.available,
            violations: [.init(invariant: "I1", detail: "content missing")]
        )
    }
}

#Preview("Not mounted") {
    NavigationStack {
        TrashZonePage(zone: PreviewZones.missing, violations: [])
    }
}
