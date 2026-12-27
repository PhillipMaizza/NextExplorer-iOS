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
                DSNote(L10n.TrashSettings.zoneMismatch, kind: .warning)
            }
            if !zone.events.isEmpty {
                journal
            }
        }
    }

    private var stateCard: some View {
        VStack(alignment: .leading, spacing: .space8) {
            Card {
                Text(zone.isAvailable ? L10n.VersionedFiles.sortBytes : zone.stateLine)
                    .type(.body2(.regular), style: zone.isAvailable ? .primaryOnSurface : .error)
                TrashZoneUsage(zone: zone)
            }
            DSFactCard {
                DSFactRow(L10n.TrashSettings.items, amount(zone.itemCount, zone.usedBytes))
                DSFactRow(L10n.Browse.actionVersions, amount(zone.versionCount, zone.versionBytes))
                DSFactRow(L10n.TrashSettings.lastCleanUp, zone.lastCleanUp)
            }
        }
    }

    private func amount(_ count: Int, _ bytes: Int) -> String {
        ServerSettingsMetrics.joined([count.formatted(), ServerSettingsFormat.bytes(bytes)])
    }

    private var journal: some View {
        VStack(alignment: .leading, spacing: .space8) {
            DSFieldLabel(L10n.TrashSettings.journalHeader).cardTitleEdge()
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
