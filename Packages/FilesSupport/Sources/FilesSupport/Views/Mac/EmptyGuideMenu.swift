#if os(macOS)
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let highlightTint: Double = .opacitySelection
        static let menuWidth: CGFloat = 220
    }

    struct EmptyGuideMenu: View {
        enum Item: CaseIterable {
            case open, favorite, share, offline, delete

            var title: String {
                switch self {
                case .open: L10n.Browse.open
                case .share: L10n.Browse.actionShare
                case .offline: L10n.Browse.actionAvailableOffline
                case .favorite: L10n.Browse.actionAddToFavorites
                case .delete: L10n.Browse.actionDelete
                }
            }

            var icon: Image {
                switch self {
                case .open: IconKit.open
                case .share: IconKit.regularSidebarShared
                case .offline: IconKit.download
                case .favorite: IconKit.star
                case .delete: IconKit.delete
                }
            }
        }

        let highlighted: Item

        var body: some View {
            VStack(alignment: .leading, spacing: .zero) {
                ForEach(Item.allCases, id: \.self) { item in
                    if item == .favorite || item == .delete {
                        ActionMenuDivider()
                    }
                    ActionMenuRow(item.title, icon: item.icon, isDestructive: item == .delete)
                        .background(
                            item == highlighted ? Color.accent.opacity(Metrics.highlightTint) : Color.clear,
                            in: RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                        )
                }
            }
            .padding(.space4)
            .frame(width: Metrics.menuWidth)
            .background(Color.regularCard, in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                    .strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline)
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    #Preview("Menu") {
        EmptyGuideMenu(highlighted: .offline)
            .padding()
            .background(Color.regularCard)
    }

    #Preview("Menu, dark") {
        EmptyGuideMenu(highlighted: .share)
            .padding()
            .background(Color.regularCard)
            .preferredColorScheme(.dark)
    }
#endif
