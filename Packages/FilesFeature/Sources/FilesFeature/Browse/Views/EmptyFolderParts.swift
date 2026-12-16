import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct EmptyFolderAction: Identifiable {
    let title: String
    let icon: Image
    let shortcut: KeyboardShortcut
    var isEnabled = true
    let perform: () -> Void

    var id: String {
        title
    }
}

struct EmptyFolderTile: View {
    let title: String
    let icon: Image
    let shortcut: String?

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            HStack(spacing: .space4) {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: EmptyFolderMetrics.tileIconSize, height: EmptyFolderMetrics.tileIconSize)
                    .foregroundStyle(Color.accent)
                Spacer(minLength: .space4)
                if let shortcut {
                    Text(shortcut)
                        .type(.caption(.regular), style: .secondary)
                        .monospacedDigit()
                }
            }
            Text(title)
                .type(.label4)
                .foregroundStyle(Color.primaryDS)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
        }
        .padding(.space12)
        .frame(maxWidth: .infinity, minHeight: EmptyFolderMetrics.tileMinHeight, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: .radiusControl).fill(Color.backgroundSecondary))
        .overlay(
            RoundedRectangle(cornerRadius: .radiusControl)
                .stroke(Color.borderPrimary, lineWidth: .borderWidthHairline)
        )
        .contentShape(RoundedRectangle(cornerRadius: .radiusControl))
        .opacity(isEnabled ? 1 : EmptyFolderMetrics.disabledOpacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }
}

struct EmptyFolderUploadLabel: View {
    var body: some View {
        HStack(spacing: .space8) {
            IconKit.upload.iconFrame(.iconSmall)
            Text(L10n.Uploads.menuTitle)
        }
        .type(.label3)
        .foregroundStyle(Color.onAccent)
        .padding(.horizontal, .space24)
        .frame(maxWidth: .infinity, minHeight: .size48)
        .background(RoundedRectangle(cornerRadius: .radiusControl).fill(Color.accent))
        .contentShape(RoundedRectangle(cornerRadius: .radiusControl))
    }
}

enum EmptyFolderMetrics {
    static let compactMaxWidth: CGFloat = 360
    static let padMaxWidth: CGFloat = 560
    static let macMaxWidth: CGFloat = 400
    static let padColumns = 4
    static let macColumns = 2
    static let tileMinHeight: CGFloat = .size72
    static let tileIconSize: CGFloat = .size20
    static let disabledOpacity: Double = .opacityDim
}

#Preview("Empty folder parts") {
    VStack(spacing: .space16) {
        EmptyFolderTile(title: "Create Folder", icon: IconKit.newFolder, shortcut: "⇧⌘N")
        EmptyFolderUploadLabel()
    }
    .padding(.space24)
}
