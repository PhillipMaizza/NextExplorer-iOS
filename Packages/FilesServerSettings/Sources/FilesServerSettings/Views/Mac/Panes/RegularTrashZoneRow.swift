import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct RegularTrashZoneRow: View {
    let zone: TrashZone
    let problems: Int
    @State private var disclosure = DisclosureState.collapsed

    private var counts: String {
        ServerSettingsMetrics.joined([
            L10n.Common.pair(L10n.Shared.itemCount(zone.itemCount), ServerSettingsFormat.bytes(zone.usedBytes)),
            L10n.Common.pair(
                L10n.VersionedFiles.versionCount(zone.versionCount),
                ServerSettingsFormat.bytes(zone.versionBytes)
            ),
        ])
    }

    private var info: [String] {
        let usage = zone.isAvailable
            ? [
                L10n.TrashSettings.usage(
                    ServerSettingsFormat.bytes(zone.heldBytes),
                    zone.budgetLine
                ),
                L10n.TrashSettings.lastPass(zone.lastPassLine),
            ]
            : []
        return usage + zone.events.map(TrashEventLabel.text(for:))
    }

    private var moreInfoButton: some View {
        Button {
            withAnimation(DSMotion.contentReveal) { disclosure.toggle() }
        } label: {
            HStack(spacing: .space4) {
                Text(L10n.Common.moreInfo)
                IconKit.chevronDown
                    .imageScale(.small)
                    .rotationEffect(.degrees(disclosure.isExpanded ? 180 : 0))
            }
            .type(.body3(.semibold))
            .foregroundStyle(Color.accentText)
            .contentShape(Rectangle())
            .dsMinimumHitTarget()
        }
        .buttonStyle(.plain)
        .padding(.top, .space4)
        .accessibilityValue(disclosure.isExpanded ? L10n.Common.on : L10n.Common.off)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: .space8) {
            Rectangle()
                .fill(Color.regularLine)
                .frame(height: .borderWidthHairline)
            ForEach(info, id: \.self) { line in
                Text(line)
                    .type(.body3(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, .space16)
        .padding(.bottom, .space12)
        .transition(.opacity)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            FormRow {
                VStack(alignment: .leading, spacing: .space2) {
                    Text(zone.kind.label(name: zone.name, ownerName: zone.ownerName))
                    if zone.isAvailable {
                        Text(counts).type(.body3(.regular), style: .secondary)
                    }
                    if !info.isEmpty {
                        moreInfoButton
                    }
                }
                .padding(.vertical, .space4)
            } control: {
                HStack(spacing: .space8) {
                    if problems > 0 {
                        DSChip(text: L10n.TrashSettings.zoneProblems(problems), tone: .red)
                    }
                    DSChip(text: zone.stateLine, tone: zone.isAvailable ? .green : .red)
                }
            }
            if disclosure.isExpanded {
                details
            }
        }
    }
}

#Preview("Zones") {
    FormGroup(L10n.TrashSettings.zonesHeader) {
        RegularTrashZoneRow(zone: PreviewZones.available, problems: 0)
        RegularTrashZoneRow(zone: PreviewZones.available, problems: 2)
        RegularTrashZoneRow(zone: PreviewZones.missing, problems: 0)
    }
    .padding()
    .previewCanvasWidth(.dialog)
    .background(Color.regularCard)
}
