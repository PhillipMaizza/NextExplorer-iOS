#if os(macOS)
    import AppStorageKeys
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let bulletIconSize: CGFloat = .size16
    }

    extension EnvironmentValues {
        @Entry var showMacSharedWithMe: SectionOpener?
        @Entry var showMacEnclosingFolder: SectionOpener?
        @Entry var showMacPreviousFolder: SectionOpener?
        @Entry var retryMacFolder: SectionOpener?
        @Entry var canOpenMacAccessRules = false
    }

    struct MacEmptyGuideKey: PreferenceKey {
        static let defaultValue: ListGuide? = nil

        static func reduce(value: inout ListGuide?, nextValue: () -> ListGuide?) {
            value = value ?? nextValue()
        }
    }

    extension View {
        func macEmptyGuide(_ guide: ListGuide?) -> some View {
            preference(key: MacEmptyGuideKey.self, value: guide)
        }

        func macFailureGuide(_ guide: ListGuide?) -> some View {
            transformPreference(MacEmptyGuideKey.self) { value in
                value = guide ?? value
            }
        }

        func macEmptyGuideOverlay() -> some View {
            overlayPreferenceValue(MacEmptyGuideKey.self) { guide in
                ZStack {
                    if let guide {
                        MacListGuideView(guide: guide)
                            .transition(.opacity)
                    }
                }
                .animation(DSMotion.stateFade, value: guide)
            }
        }
    }

    struct MacEmptyGuideMessage: View {
        enum Destination {
            case browse, sharedWithMe

            var title: String {
                switch self {
                case .browse: L10n.EmptyGuide.goToBrowse
                case .sharedWithMe: L10n.EmptyGuide.goToShared
                }
            }
        }

        let message: String
        var destination: Destination? = .browse
        @Environment(\.showBrowse) private var showBrowse
        @Environment(\.showMacSharedWithMe) private var showSharedWithMe

        var body: some View {
            Text(message)
                .type(.body1(.regular), style: .secondary)
            if let destination, let open = opener(for: destination) {
                Button(destination.title) { open() }
                    .buttonStyle(.regularDS(.primary))
                    .padding(.top, .space4)
            }
        }

        private func opener(for destination: Destination) -> SectionOpener? {
            switch destination {
            case .browse: showBrowse
            case .sharedWithMe: showSharedWithMe
            }
        }
    }

    struct MacMenuEmptyGuide: View {
        let title: String
        let message: String
        let highlighted: EmptyGuideMenu.Item

        var body: some View {
            EmptyGuide(title: title) {
                EmptyGuideMenu(highlighted: highlighted)
            } detail: {
                MacEmptyGuideMessage(message: message)
            }
        }
    }

    struct MacReadOnlyFolderGuide: View {
        let canDownload: Bool
        private var guide: ListGuide {
            .readOnlyFolder(canDownload: canDownload)
        }

        @Environment(\.showMacEnclosingFolder) private var enclosingFolder
        @Environment(\.canOpenMacAccessRules) private var canOpenAccessRules
        @Environment(\.openSettings) private var openSettings
        @AppStorage(AppStorageKeys.macSettingsPane) private var settingsPane = SettingsCategory.appearance

        var body: some View {
            EmptyGuide(title: guide.title) {
                EmptyGuideTile(icon: guide.macIcon)
            } detail: {
                ForEach(Array(guide.bullets.enumerated()), id: \.offset) { _, bullet in
                    EmptyGuideBullet(icon: bullet.macIcon, text: bullet.text)
                }
                HStack(spacing: .space8) {
                    if let enclosingFolder {
                        Button { enclosingFolder() } label: {
                            Label {
                                Text(L10n.Menu.enclosingFolder)
                            } icon: {
                                IconKit.regularToolbarUp
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: Metrics.bulletIconSize, height: Metrics.bulletIconSize)
                            }
                        }
                        .buttonStyle(.regularDS(.primary))
                    }
                    if canOpenAccessRules {
                        Button(L10n.EmptyGuide.openAccessRules(L10n.AccessRules.navigationTitle)) {
                            settingsPane = .accessRules
                            openSettings()
                        }
                        .buttonStyle(.regularDS(.outline))
                    }
                }
                .padding(.top, .space8)
            }
        }
    }

    extension ListGuide {
        var menuMessage: String {
            switch self {
            case .favorites: L10n.EmptyGuide.favoritesBody(L10n.Browse.actionAddToFavorites, L10n.Favorites.actionEdit)
            case .sharedByMe: L10n.EmptyGuide.sharedBody(L10n.Browse.actionShare)
            case .offline: L10n.EmptyGuide.offlineBody(L10n.Browse.actionAvailableOffline)
            default: message ?? ""
            }
        }

        var menuHighlight: EmptyGuideMenu.Item {
            switch self {
            case .sharedByMe: .share
            case .offline: .offline
            default: .favorite
            }
        }
    }

    struct MacListGuideView: View {
        let guide: ListGuide

        var body: some View {
            switch guide {
            case .favorites, .sharedByMe, .offline:
                MacMenuEmptyGuide(
                    title: guide.title,
                    message: guide.menuMessage,
                    highlighted: guide.menuHighlight
                )
            case .sharedWithMe, .browseRootUnassigned:
                EmptyGuide(title: guide.title) {
                    EmptyGuideTile(icon: guide.macIcon)
                } detail: {
                    MacEmptyGuideMessage(
                        message: guide.message ?? "",
                        destination: guide == .sharedWithMe ? nil : .sharedWithMe
                    )
                }
            case .trash, .browseRootNoVolumes:
                EmptyGuide(title: guide.title) {
                    EmptyGuideTile(icon: guide.macIcon)
                } detail: {
                    ForEach(Array(guide.bullets.enumerated()), id: \.offset) { _, bullet in
                        EmptyGuideBullet(icon: bullet.macIcon, text: bullet.text)
                    }
                }
            case let .readOnlyFolder(canDownload):
                MacReadOnlyFolderGuide(canDownload: canDownload)
            case .folderMissing:
                MacFolderMissingGuide()
            case let .serverProblem(statusCode):
                MacServerProblemGuide(statusCode: statusCode)
            }
        }
    }

    #Preview("Shared with me") {
        MacListGuideView(guide: .sharedWithMe)
            .frame(width: 900, height: 500)
            .background(Color.regularCard)
    }

    #Preview("Menu guide") {
        MacListGuideView(guide: .favorites)
            .environment(\.showBrowse, SectionOpener {})
            .frame(width: 900, height: 500)
            .background(Color.regularCard)
    }

    #Preview("Menu guide, narrow, dark") {
        MacListGuideView(guide: .offline)
            .environment(\.showBrowse, SectionOpener {})
            .frame(width: 520, height: 560)
            .background(Color.regularCard)
            .preferredColorScheme(.dark)
    }

    #Preview("Browse root, unassigned") {
        MacListGuideView(guide: .browseRootUnassigned)
            .environment(\.showMacSharedWithMe, SectionOpener {})
            .frame(width: 900, height: 500)
            .background(Color.regularCard)
    }

    #Preview("Browse root, no volumes, dark") {
        MacListGuideView(guide: .browseRootNoVolumes)
            .frame(width: 900, height: 500)
            .background(Color.regularCard)
            .preferredColorScheme(.dark)
    }

    #Preview("Trash") {
        MacListGuideView(guide: .trash(retentionDays: 30))
            .frame(width: 900, height: 500)
            .background(Color.regularCard)
    }
#endif
