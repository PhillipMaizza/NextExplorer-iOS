#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let spacing: CGFloat = .space12
        static let liftHeight: CGFloat = 76
        static let liftPadding: CGFloat = .size18
        static let liftSpacing: CGFloat = 14
        static let radius: CGFloat = .size18
        static let folderTileSize: CGFloat = .size44
        static let ringSize: CGFloat = 66
        static let ringTrailing: CGFloat = .space16
        static let rowHeight: CGFloat = .size44
        static let rowPadding: CGFloat = .size18
        static let rowSpacing: CGFloat = 14
        static let rowIconSize: CGFloat = 22
        static let sectionGap: CGFloat = .space8
        static let litTint: Double = .opacitySelection
        static let fadeIn: CGFloat = 0.34
        static let fadeOut: CGFloat = 0.66
    }

    enum TouchMenuEntry: Equatable {
        case action(TouchMenuAction)
        case gap
    }

    enum TouchMenuAction: CaseIterable {
        case getInfo, rename, compress, copy, move, copyTo, shareLink, offline, favorite, delete

        private static let sliceReach = 2

        static let sections: [[Self]] = [
            [.getInfo],
            [.rename, .compress, .copy, .move, .copyTo],
            [.shareLink],
            [.offline, .favorite],
            [.delete],
        ]

        var menuSlice: [TouchMenuEntry] {
            let flat = Self.sections.enumerated().flatMap { index, section in
                (index == 0 ? [] : [TouchMenuEntry.gap]) + section.map(TouchMenuEntry.action)
            }
            guard let at = flat.firstIndex(of: .action(self)) else { return [] }
            return Array(flat[max(0, at - Self.sliceReach) ... min(flat.count - 1, at + Self.sliceReach)])
        }

        var title: String {
            switch self {
            case .getInfo: L10n.Browse.actionGetInfo
            case .rename: L10n.Browse.actionRename
            case .compress: L10n.Browse.actionCompress
            case .copy: L10n.Browse.actionCopy
            case .move: MoveActionStyle.title
            case .copyTo: L10n.Browse.actionCopyTo
            case .shareLink: L10n.Browse.actionShare
            case .offline: L10n.Browse.actionKeepOffline
            case .favorite: L10n.Browse.actionAddToFavorites
            case .delete: L10n.Browse.actionDelete
            }
        }

        var tint: Color {
            switch self {
            case .delete: Color.negativeText
            case .getInfo, .rename, .compress, .copy, .move, .copyTo, .shareLink, .offline, .favorite: Color.primaryDS
            }
        }

        var icon: Image {
            switch self {
            case .getInfo: MenuIcon.getInfo.image
            case .rename: MenuIcon.rename.image
            case .compress: MenuIcon.compress.image
            case .copy: MenuIcon.copy.image
            case .move: MenuIcon.move.image
            case .copyTo: MenuIcon.copyTo.image
            case .shareLink: MenuIcon.shareLink.image
            case .offline: MenuIcon.keepOffline.image
            case .favorite: MenuIcon.favorite(isOn: false).image
            case .delete: MenuIcon.delete.image
            }
        }
    }

    struct TouchMenuArt: View {
        static let width: CGFloat = 320

        let lit: TouchMenuAction

        var body: some View {
            VStack(spacing: Metrics.spacing) {
                liftedRow
                menuSlice
            }
            .frame(width: Self.width)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }

        private var liftedRow: some View {
            HStack(spacing: Metrics.liftSpacing) {
                FolderTile(size: Metrics.folderTileSize)
                VStack(alignment: .leading, spacing: .zero) {
                    Text(L10n.Filter.documents)
                        .type(.body1(.bold), style: .primaryOnSurface)
                    Text(Date.now, format: .dateTime.day().month(.abbreviated).year())
                        .type(.body3(.regular), style: .secondary)
                }
                .lineLimit(1)
                Spacer(minLength: .zero)
            }
            .padding(.horizontal, Metrics.liftPadding)
            .frame(height: Metrics.liftHeight)
            .background {
                RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous)
                    .fill(Color.regularCard)
                    .elevation(.level16)
            }
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous)
                    .strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline)
            }
            .overlay(alignment: .trailing) {
                Circle()
                    .fill(Color.accent.opacity(Metrics.litTint))
                    .frame(width: Metrics.ringSize, height: Metrics.ringSize)
                    .padding(.trailing, Metrics.ringTrailing)
            }
        }

        private var menuSlice: some View {
            let slice = lit.menuSlice
            return VStack(spacing: .zero) {
                ForEach(Array(slice.enumerated()), id: \.offset) { index, entry in
                    switch entry {
                    case .gap:
                        Color.regularLine.frame(height: Metrics.sectionGap)
                    case let .action(action):
                        row(action)
                            .overlay(alignment: .top) {
                                if index > 0, slice[index - 1] != .gap {
                                    Color.regularLine.frame(height: .borderWidthHairline)
                                }
                            }
                    }
                }
            }
            .background(Color.regularRaisedSurface)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: .zero),
                        .init(color: .black, location: Metrics.fadeIn),
                        .init(color: .black, location: Metrics.fadeOut),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }

        private func row(_ action: TouchMenuAction) -> some View {
            let isLit = action == lit
            return HStack(spacing: Metrics.rowSpacing) {
                action.icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                Text(action.title)
                    .type(.body1(isLit ? .semibold : .regular))
                    .lineLimit(1)
                Spacer(minLength: .zero)
            }
            .foregroundStyle(action.tint)
            .padding(.horizontal, Metrics.rowPadding)
            .frame(height: Metrics.rowHeight)
            .background(isLit ? Color.accent.opacity(Metrics.litTint) : Color.clear)
        }
    }

    #Preview("Touch menu art") {
        HStack(alignment: .top, spacing: .space32) {
            TouchMenuArt(lit: .favorite)
            TouchMenuArt(lit: .shareLink)
            TouchMenuArt(lit: .offline)
        }
        .padding(.space48)
        .background(Color.regularCard)
        .regularPalette()
    }

    #Preview("Touch menu art, dark") {
        TouchMenuArt(lit: .favorite)
            .padding(.space48)
            .background(Color.regularCard)
            .regularPalette()
            .preferredColorScheme(.dark)
    }
#endif
