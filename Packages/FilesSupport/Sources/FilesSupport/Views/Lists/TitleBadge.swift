import DesignSystem
import SwiftUI

public struct TitleBadge {
    let icon: Image
    let label: String
    let tint: Color
    let onTap: () -> Void

    public init(icon: Image, label: String, tint: Color = .accent, onTap: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.tint = tint
        self.onTap = onTap
    }
}

struct TitleBadgeButton: View {
    let badge: TitleBadge

    var body: some View {
        Button(action: badge.onTap) {
            badge.icon
                .resizable()
                .scaledToFit()
                .frame(width: .iconSmall, height: .iconSmall)
                .foregroundStyle(badge.tint)
                .padding(.space12)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-.space12)
        .accessibilityLabel(badge.label)
    }
}

#Preview("Title badge") {
    HStack(spacing: .space4) {
        Text(verbatim: "Documents").type(.headline2, style: .primaryOnSurface)
        TitleBadgeButton(badge: TitleBadge(icon: IconKit.homeFill, label: "Home Folder", onTap: {}))
    }
    .padding()
}
