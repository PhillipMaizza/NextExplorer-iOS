import DesignSystem
import Localization
import SwiftUI

struct SettingsValueLabel: View {
    let title: String
    let value: String
    let icon: Image

    var body: some View {
        Label {
            HStack(spacing: .space8) {
                DSTitleValueStack {
                    Text(title).type(.body2(.regular), style: .primaryOnSurface)
                } value: {
                    Text(value).type(.body2(.regular), style: .secondary)
                }
                DSChevron()
            }
        } icon: {
            icon
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.secondaryDS)
                .frame(width: .size20, height: .size20)
        }
    }
}

#Preview {
    List {
        SettingsValueLabel(title: L10n.Settings.rowDefaultSort, value: L10n.Sort.name, icon: IconKit.sort)
    }
}
