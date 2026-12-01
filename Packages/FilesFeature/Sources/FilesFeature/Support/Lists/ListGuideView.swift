#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let tileSize: CGFloat = .size64
        static let wideTileSize: CGFloat = .size96
    }

    struct ListGuideView: View {
        let guide: ListGuide
        @Environment(\.isRegularLayout) private var isRegularLayout
        @State private var isLandscape = false

        private var isWide: Bool {
            isRegularLayout && isLandscape
        }

        var body: some View {
            Group {
                if isRegularLayout, usesRegularGuide {
                    RegularEmptyGuide(title: title, isWide: isLandscape, showsBrowse: touchAction != nil) {
                        if let touchAction {
                            TouchMenuArt(lit: touchAction)
                        } else {
                            EmptyGuideTile(icon: icon, size: Metrics.wideTileSize)
                        }
                    } detail: {
                        regularDetail
                    }
                } else {
                    EmptyGuide(title: title, isWide: isWide) {
                        EmptyGuideTile(icon: icon, size: isWide ? Metrics.wideTileSize : Metrics.tileSize)
                    } detail: {
                        detail
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isLandscape = $0 }
        }

        private var usesRegularGuide: Bool {
            switch guide {
            case .favorites, .sharedByMe, .sharedWithMe, .offline, .trash: true
            default: false
            }
        }

        @ViewBuilder
        private var regularDetail: some View {
            if let touchBody {
                paragraphs(touchBody)
            } else if guide == .sharedWithMe {
                paragraphs(L10n.Shared.emptyWithMe)
            } else {
                detail
            }
        }

        private func paragraphs(_ text: String) -> some View {
            ForEach(Array(text.split(separator: "\n").enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph)
                    .type(.subtitle1, style: .secondary)
            }
        }

        private var touchAction: TouchMenuAction? {
            switch guide {
            case .favorites: .favorite
            case .sharedByMe: .shareLink
            case .offline: .offline
            default: nil
            }
        }

        private var touchBody: String? {
            switch guide {
            case .favorites: L10n.EmptyGuide.favoritesBodyTouch(
                    L10n.Browse.actionAddToFavorites,
                    L10n.Favorites.actionEdit
                )
            case .sharedByMe: L10n.EmptyGuide.sharedBodyTouch(L10n.Browse.actionShare)
            case .offline: L10n.EmptyGuide.offlineBodyTouch(L10n.Browse.actionAvailableOffline)
            default: nil
            }
        }

        private var title: String {
            switch guide {
            case .favorites: isRegularLayout ? L10n.EmptyGuide.favoritesTitleTouch : L10n.EmptyGuide.favoritesTitle
            case .sharedByMe: L10n.EmptyGuide.sharedTitle
            case .sharedWithMe: L10n.EmptyGuide.sharedWithMeTitle
            case .offline: L10n.EmptyGuide.offlineTitleDevice
            case .trash: L10n.EmptyGuide.trashTitle
            case .browseRootUnassigned: L10n.EmptyGuide.browseRootUnassignedTitle
            case .browseRootNoVolumes: L10n.EmptyGuide.browseRootNoVolumesTitle
            case .readOnlyFolder: L10n.EmptyGuide.readOnlyTitle
            case .folderMissing: L10n.EmptyGuide.folderMissingTitle
            case .serverProblem: L10n.EmptyGuide.serverProblemTitle
            }
        }

        private var icon: Image {
            switch guide {
            case .favorites: IconKit.star
            case .sharedByMe, .sharedWithMe: IconKit.link
            case .offline: IconKit.availableOffline
            case .trash: IconKit.delete
            case .browseRootUnassigned, .browseRootNoVolumes: IconKit.server
            case .readOnlyFolder: IconKit.lock
            case .folderMissing: IconKit.folder
            case .serverProblem: IconKit.warning
            }
        }

        @ViewBuilder
        private var detail: some View {
            switch guide {
            case .favorites, .sharedByMe, .offline:
                if let touchBody {
                    message(touchBody)
                }
            case .sharedWithMe:
                message(L10n.Shared.emptyWithMe)
            case let .trash(retentionDays):
                if let retentionDays {
                    EmptyGuideBullet(icon: IconKit.time, text: L10n.Trash.subtitle(retentionDays))
                }
                EmptyGuideBullet(icon: IconKit.restore, text: L10n.EmptyGuide.trashRestore)
                EmptyGuideBullet(icon: IconKit.link, text: L10n.EmptyGuide.trashShareLinks)
            case .browseRootUnassigned:
                message(L10n.EmptyGuide.browseRootUnassignedBody)
            case .browseRootNoVolumes:
                EmptyGuideBullet(icon: IconKit.folder, text: L10n.EmptyGuide.browseRootVolumeFolders)
                EmptyGuideBullet(icon: IconKit.server, text: L10n.EmptyGuide.browseRootAddFolder)
            case let .readOnlyFolder(canDownload):
                EmptyGuideBullet(
                    icon: IconKit.eye,
                    text: canDownload ? L10n.EmptyGuide.readOnlyOpen : L10n.EmptyGuide.readOnlyOpenOnly
                )
                EmptyGuideBullet(icon: IconKit.lock, text: L10n.EmptyGuide.readOnlyLocked)
            case .folderMissing:
                message(L10n.EmptyGuide.folderMissingBody)
            case .serverProblem:
                message(L10n.EmptyGuide.serverProblemBody)
            }
        }

        private func message(_ text: String) -> some View {
            Text(text)
                .type(.body1(.regular), style: .secondary)
        }
    }

    #Preview("Favorites") {
        ListGuideView(guide: .favorites)
            .background(Color.backgroundPrimary)
    }

    #Preview("Trash, dark") {
        ListGuideView(guide: .trash(retentionDays: 30))
            .background(Color.backgroundPrimary)
            .preferredColorScheme(.dark)
    }

    #Preview("Read only folder") {
        ListGuideView(guide: .readOnlyFolder(canDownload: true))
            .background(Color.backgroundPrimary)
    }

    #Preview("Trash, iPad landscape, dark") {
        ListGuideView(guide: .trash(retentionDays: 30))
            .frame(width: 1000, height: 600)
            .background(Color.macCard)
            .environment(\.isRegularLayout, true)
            .preferredColorScheme(.dark)
    }

    #Preview("Browse root, no volumes") {
        ListGuideView(guide: .browseRootNoVolumes)
            .background(Color.backgroundPrimary)
    }
#endif
