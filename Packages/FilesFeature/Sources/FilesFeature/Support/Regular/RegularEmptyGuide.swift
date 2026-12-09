#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let wideSpacing: CGFloat = .size64
        static let tileSpacing: CGFloat = .space24
        static let tallSpacing: CGFloat = .space32
        static let tallMaxWidth: CGFloat = 560
        static let copyMaxWidth: CGFloat = 520
        static let copySpacing: CGFloat = 14
        static let buttonTopGap: CGFloat = 10
        static let lift: CGFloat = .size96
    }

    struct RegularEmptyGuide<Art: View, Detail: View>: View {
        let title: String
        let isWide: Bool
        let showsBrowse: Bool
        var artWidth: CGFloat = TouchMenuArt.width
        @ViewBuilder let art: () -> Art
        @ViewBuilder let detail: () -> Detail
        @Environment(\.showBrowse) private var showBrowse

        var body: some View {
            Group {
                if isWide {
                    HStack(spacing: artWidth == TouchMenuArt.width ? Metrics.wideSpacing : Metrics.tileSpacing) {
                        art().frame(width: artWidth)
                        copy
                    }
                } else {
                    VStack(alignment: .leading, spacing: Metrics.tallSpacing) {
                        art().frame(width: artWidth, alignment: .leading)
                        copy
                    }
                    .frame(maxWidth: Metrics.tallMaxWidth, alignment: .leading)
                }
            }
            .padding(.horizontal, .space32)
            .padding(.bottom, Metrics.lift)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }

        private var copy: some View {
            VStack(alignment: .leading, spacing: Metrics.copySpacing) {
                VStack(alignment: .leading, spacing: Metrics.copySpacing) {
                    Text(title)
                        .type(.headline2, style: .primaryOnSurface)
                    detail()
                }
                .accessibilityElement(children: .combine)
                if showsBrowse, let showBrowse {
                    Button(L10n.EmptyGuide.goToBrowse) { showBrowse() }
                        .buttonStyle(.regularDS(.primary, size: .large))
                        .padding(.top, Metrics.buttonTopGap)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: Metrics.copyMaxWidth, alignment: .leading)
        }
    }

    @MainActor
    private func previewGuide(_ guide: ListGuide, size: CGSize) -> some View {
        ListGuideView(guide: guide)
            .environment(\.screen, .padLandscape)
            .environment(\.showBrowse, SectionOpener {})
            .frame(width: size.width, height: size.height)
            .background(Color.regularCard)
            .regularPalette()
    }

    #Preview("Favorites, landscape") {
        previewGuide(.favorites, size: CGSize(width: 1000, height: 760))
    }

    #Preview("Favorites, portrait, dark") {
        previewGuide(.favorites, size: CGSize(width: 840, height: 1180))
            .preferredColorScheme(.dark)
    }

    #Preview("Shared by me, landscape") {
        previewGuide(.sharedByMe, size: CGSize(width: 1000, height: 760))
    }

    #Preview("Shared with me, portrait") {
        previewGuide(.sharedWithMe, size: CGSize(width: 840, height: 1180))
    }

    #Preview("Offline, landscape, dark") {
        previewGuide(.offline, size: CGSize(width: 1000, height: 760))
            .preferredColorScheme(.dark)
    }

    #Preview("Trash, landscape") {
        previewGuide(.trash(retentionDays: 30), size: CGSize(width: 1000, height: 760))
    }
#endif
