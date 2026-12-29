import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let glyphSize: CGFloat = .size20
    static let starSize: CGFloat = .size12
    static let nameSpacing: CGFloat = .space4
}

struct GridTileMark: View {
    let icon: Image
    let label: String
    var tint = Color.accent
    var size = Constants.glyphSize
    var opacity = 1.0

    static var offline: GridTileMark {
        GridTileMark(
            icon: IconKit.downloadFill,
            label: L10n.Offline.badgeAvailable,
            tint: .tertiaryText,
            size: .size12,
            opacity: .opacityHalf
        )
    }

    var body: some View {
        icon
            .resizable()
            .scaledToFit()
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .elevation(.level1)
            .opacity(opacity)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(label)
    }
}

extension GridTileSelection {
    func nameStyle(isHidden: Bool) -> Typography.TextStyle {
        isHidden ? .tertiary : .primaryOnSurface
    }
}

/// A grid tile's name, with a small accent star after it when the item is a favorite.
struct GridTileName: View {
    let name: String
    let type: Typography.TextType
    let style: Typography.TextStyle
    let isFavorite: Bool
    var isAvailableOffline = false
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Constants.nameSpacing) {
            Text(name)
                .type(type, style: style)
                .lineLimit(isRegularLayout || name.contains(where: \.isWhitespace) ? 2 : 1)
                .truncationMode(.middle)
                .multilineTextAlignment(.leading)
            if isFavorite {
                IconKit.starFill
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Color.accent)
                    .frame(width: Constants.starSize, height: Constants.starSize)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityLabel(L10n.Favorites.accessibilityBadge)
            }
            if isAvailableOffline {
                GridTileMark.offline
            }
        }
        .animation(DSMotion.pop, value: isFavorite)
    }
}

#Preview("Names") {
    VStack(alignment: .leading, spacing: .space12) {
        GridTileName(name: "Bills", type: .body2(.semibold), style: .primaryOnSurface, isFavorite: true)
        GridTileName(
            name: "A favorite with a name long enough to wrap",
            type: .body3(.semibold),
            style: .primaryOnSurface,
            isFavorite: true
        )
        .frame(width: 140, alignment: .leading)
        GridTileName(name: "Address Book", type: .body2(.semibold), style: .link, isFavorite: false)
    }
    .padding(.space16)
    .background(Color.backgroundPrimary)
}

#Preview("Offline mark, dark") {
    GridTileMark.offline
        .padding(.space16)
        .background(Color.backgroundPrimary)
        .preferredColorScheme(.dark)
}
