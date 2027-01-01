import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let rowSpacing: CGFloat = .space2
    static let iconSize: CGFloat = .size20
}

struct SettingsRadioRow: View {
    let title: String
    var subtitle: String?
    var icon: Image?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                if let icon {
                    Label {
                        titles
                    } icon: {
                        icon
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(Color.secondaryDS)
                            .frame(width: Constants.iconSize, height: Constants.iconSize)
                    }
                } else {
                    titles
                }
                Spacer()
                DSSelectionIndicator(isSelected: isSelected, mark: .radio)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(DSMotion.pop, value: isSelected)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: Constants.rowSpacing) {
            Text(title).type(.body2(.regular), style: .primaryOnSurface)
            if let subtitle {
                Text(subtitle).type(.body3(.regular), style: .secondary)
            }
        }
    }
}

#Preview {
    List {
        SettingsRadioRow(title: L10n.Sort.name, icon: IconKit.textformat, isSelected: true) {}
        SettingsRadioRow(title: L10n.Sort.size, icon: IconKit.drive, isSelected: false) {}
        SettingsRadioRow(
            title: L10n.Language.systemDefault,
            subtitle: L10n.Language.systemDefaultSubtitle,
            isSelected: false
        ) {}
    }
}
