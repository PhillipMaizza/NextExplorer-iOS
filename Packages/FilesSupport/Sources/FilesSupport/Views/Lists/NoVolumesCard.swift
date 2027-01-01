#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    public struct NoVolumesCard: View {
        private let guide: ListGuide
        private let onOpenShared: () -> Void
        private let onRefresh: () -> Void

        public init(guide: ListGuide, onOpenShared: @escaping () -> Void, onRefresh: @escaping () -> Void) {
            self.guide = guide
            self.onOpenShared = onOpenShared
            self.onRefresh = onRefresh
        }

        private var message: String {
            guide.message ?? guide.bullets.map(\.text).joined(separator: " ")
        }

        public var body: some View {
            EmptyCard(
                icons: EmptyCardIcons(
                    leading: [IconKit.document, IconKit.folder],
                    highlighted: IconKit.serverRack,
                    trailing: [IconKit.folder, IconKit.photo]
                ),
                title: guide.title,
                message: message
            ) {
                VStack(spacing: .space12) {
                    if guide == .browseRootUnassigned {
                        Button(L10n.EmptyGuide.goToShared, action: onOpenShared)
                            .buttonStyle(.ds(.primary, width: .full))
                    }
                    Button(L10n.Menu.refresh, action: onRefresh)
                        .buttonStyle(.ds(guide == .browseRootUnassigned ? .secondary : .primary, width: .full))
                }
            }
        }
    }

    #Preview("No volumes assigned") {
        NoVolumesCard(guide: .browseRootUnassigned, onOpenShared: {}, onRefresh: {})
            .background(Color.backgroundPrimary)
    }

    #Preview("Server without volumes") {
        NoVolumesCard(guide: .browseRootNoVolumes, onOpenShared: {}, onRefresh: {})
            .background(Color.backgroundPrimary)
    }
#endif
