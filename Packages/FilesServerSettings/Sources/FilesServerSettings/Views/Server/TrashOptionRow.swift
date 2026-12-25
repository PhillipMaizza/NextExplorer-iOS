import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let iconSpacing: CGFloat = .space12
    static let iconSize: CGFloat = .size20
}

struct TrashOptionRow: View {
    static let textInset = Metrics.iconSize + Metrics.iconSpacing

    let option: TrashOption

    var body: some View {
        HStack(spacing: Metrics.iconSpacing) {
            option.icon
                .resizable().scaledToFit()
                .foregroundStyle(Color.secondaryDS)
                .frame(width: Metrics.iconSize, height: Metrics.iconSize)
            DSTitleValueStack {
                VStack(alignment: .leading, spacing: .space2) {
                    Text(option.title).type(.body2(.semibold), style: .primaryOnSurface)
                    if let summary = option.summary {
                        Text(summary).type(.body3(.regular), style: .secondary)
                    }
                }
            } value: {
                Text(option.isOn ? L10n.Common.on : L10n.Common.off).type(.body2(.regular), style: .secondary)
            }
            DSChevron()
        }
        .padding(.vertical, .space12)
        .contentShape(Rectangle())
    }
}

#Preview {
    DividedCardList(
        items: TrashOption.options(trash: TrashSettings(), versions: VersionsSettings(isEnabled: false)),
        dividerInset: TrashOptionRow.textInset
    ) { TrashOptionRow(option: $0) }
        .padding()
}
