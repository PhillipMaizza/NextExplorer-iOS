import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct TrashZoneUsage: View {
    let zone: TrashZone

    var body: some View {
        if zone.isAvailable {
            DSUsageBar(fraction: zone.usedFraction)
            Text(L10n.TrashSettings.usage(ServerSettingsFormat.bytes(zone.heldBytes), zone.budgetLine))
                .type(.body3(.regular), style: .secondary)
        }
    }
}

struct TrashZoneRow: View {
    let zone: TrashZone
    let problems: Int

    var body: some View {
        HStack(spacing: .space12) {
            VStack(alignment: .leading, spacing: .space8) {
                Text(zone.kind.label(name: zone.name, ownerName: zone.ownerName))
                    .type(.body2(.semibold), style: .primaryOnSurface)
                if !zone.isAvailable {
                    Text(zone.stateLine).type(.body3(.regular), style: .error)
                }
                TrashZoneUsage(zone: zone)
                if problems > 0 {
                    Text(L10n.TrashSettings.zoneProblems(problems)).type(.body3(.regular), style: .error)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            DSChevron()
        }
        .padding(.vertical, .space12)
        .contentShape(Rectangle())
    }
}

#Preview {
    DividedCardList(items: [PreviewZones.missing, PreviewZones.available], dividerInset: .zero) { zone in
        TrashZoneRow(zone: zone, problems: zone.isAvailable ? 2 : 0)
    }
    .padding()
}
