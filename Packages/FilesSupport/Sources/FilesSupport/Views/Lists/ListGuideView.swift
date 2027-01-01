#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let tileSize: CGFloat = .size64
        static let wideTileSize: CGFloat = .size96
    }

    public struct ListGuideView: View {
        public init(guide: ListGuide) {
            self.guide = guide
        }

        let guide: ListGuide
        @Environment(\.isRegularLayout) private var isRegularLayout
        @Environment(\.showBrowse) private var showBrowse
        @State private var isLandscape = false

        private var isWide: Bool {
            isRegularLayout && isLandscape
        }

        public var body: some View {
            Group {
                if isRegularLayout, guide.usesRegularGuide {
                    RegularEmptyGuide(
                        title: title,
                        isWide: isLandscape,
                        showsBrowse: guide.touchAction != nil,
                        artWidth: guide.touchAction == nil ? Metrics.wideTileSize : TouchMenuArt.width
                    ) {
                        if let touchAction = guide.touchAction {
                            TouchMenuArt(lit: touchAction)
                        } else {
                            EmptyGuideTile(icon: guide.icon, size: Metrics.wideTileSize)
                        }
                    } detail: {
                        regularDetail
                    }
                } else {
                    EmptyGuide(title: title, isWide: isWide) {
                        EmptyGuideTile(icon: guide.icon, size: isWide ? Metrics.wideTileSize : Metrics.tileSize)
                    } detail: {
                        detail
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isLandscape = $0 }
        }

        @ViewBuilder
        private var regularDetail: some View {
            if let touchBody = guide.touchBody {
                paragraphs(touchBody)
            } else if guide == .sharedWithMe, let text = guide.message {
                paragraphs(text)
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

        private var title: String {
            guide.touchTitle(isRegularLayout: isRegularLayout)
        }

        @ViewBuilder
        private var detail: some View {
            if let touchBody = guide.touchBody {
                message(touchBody)
            } else if let text = guide.message {
                message(text)
            }
            ForEach(Array(guide.bullets.enumerated()), id: \.offset) { _, bullet in
                if let icon = bullet.icon {
                    EmptyGuideBullet(icon: icon, text: bullet.text)
                } else {
                    message(bullet.text)
                }
            }
            if !isRegularLayout, let touchAction = guide.touchAction {
                GuideMenuSlice(lit: touchAction)
                    .padding(.top, .space16)
                if let showBrowse {
                    GuideButton(L10n.EmptyGuide.goToBrowse) { showBrowse() }
                        .padding(.top, .space16)
                }
            }
        }

        private func message(_ text: String) -> some View {
            GuideBody(text)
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
            .background(Color.regularCard)
            .environment(\.screen, .padLandscape)
            .preferredColorScheme(.dark)
    }

    #Preview("Browse root, no volumes") {
        ListGuideView(guide: .browseRootNoVolumes)
            .background(Color.backgroundPrimary)
    }
#endif
