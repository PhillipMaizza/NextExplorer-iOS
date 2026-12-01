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
                    .buttonStyle(.macDS(.primary))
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
        @Environment(\.showMacEnclosingFolder) private var enclosingFolder
        @Environment(\.canOpenMacAccessRules) private var canOpenAccessRules
        @Environment(\.openSettings) private var openSettings
        @AppStorage(AppStorageKeys.macSettingsPane) private var settingsPane = MacSettingsCategory.appearance

        var body: some View {
            EmptyGuide(title: L10n.EmptyGuide.readOnlyTitle) {
                EmptyGuideTile(icon: IconKit.lock)
            } detail: {
                EmptyGuideBullet(
                    icon: IconKit.eye,
                    text: canDownload ? L10n.EmptyGuide.readOnlyOpen : L10n.EmptyGuide.readOnlyOpenOnly
                )
                EmptyGuideBullet(icon: IconKit.lock, text: L10n.EmptyGuide.readOnlyLocked)
                HStack(spacing: .space8) {
                    if let enclosingFolder {
                        Button { enclosingFolder() } label: {
                            Label {
                                Text(L10n.Menu.enclosingFolder)
                            } icon: {
                                IconKit.macToolbarUp
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: Metrics.bulletIconSize, height: Metrics.bulletIconSize)
                            }
                        }
                        .buttonStyle(.macDS(.primary))
                    }
                    if canOpenAccessRules {
                        Button(L10n.EmptyGuide.openAccessRules(L10n.AccessRules.navigationTitle)) {
                            settingsPane = .accessRules
                            openSettings()
                        }
                        .buttonStyle(.macDS(.secondary))
                    }
                }
                .padding(.top, .space8)
            }
        }
    }

    struct MacListGuideView: View {
        let guide: ListGuide

        var body: some View {
            switch guide {
            case .favorites:
                MacMenuEmptyGuide(
                    title: L10n.EmptyGuide.favoritesTitle,
                    message: L10n.EmptyGuide.favoritesBody(L10n.Browse.actionAddToFavorites, L10n.Favorites.actionEdit),
                    highlighted: .favorite
                )
            case .sharedByMe:
                MacMenuEmptyGuide(
                    title: L10n.EmptyGuide.sharedTitle,
                    message: L10n.EmptyGuide.sharedBody(L10n.Browse.actionShare),
                    highlighted: .share
                )
            case .sharedWithMe:
                EmptyGuide(title: L10n.EmptyGuide.sharedWithMeTitle) {
                    EmptyGuideTile(icon: IconKit.macSidebarShared)
                } detail: {
                    MacEmptyGuideMessage(message: L10n.Shared.emptyWithMe, destination: nil)
                }
            case .offline:
                MacMenuEmptyGuide(
                    title: L10n.EmptyGuide.offlineTitle,
                    message: L10n.EmptyGuide.offlineBody(L10n.Browse.actionAvailableOffline),
                    highlighted: .offline
                )
            case let .trash(retentionDays):
                EmptyGuide(title: L10n.EmptyGuide.trashTitle) {
                    EmptyGuideTile(icon: IconKit.delete)
                } detail: {
                    if let retentionDays {
                        EmptyGuideBullet(icon: IconKit.time, text: L10n.Trash.subtitle(retentionDays))
                    }
                    EmptyGuideBullet(icon: IconKit.restore, text: L10n.EmptyGuide.trashRestore)
                    EmptyGuideBullet(icon: IconKit.macSidebarShared, text: L10n.EmptyGuide.trashShareLinks)
                }
            case .browseRootUnassigned:
                EmptyGuide(title: L10n.EmptyGuide.browseRootUnassignedTitle) {
                    EmptyGuideTile(icon: IconKit.macSidebarBrowse)
                } detail: {
                    MacEmptyGuideMessage(message: L10n.EmptyGuide.browseRootUnassignedBody, destination: .sharedWithMe)
                }
            case let .readOnlyFolder(canDownload):
                MacReadOnlyFolderGuide(canDownload: canDownload)
            case .folderMissing:
                MacFolderMissingGuide()
            case let .serverProblem(statusCode):
                MacServerProblemGuide(statusCode: statusCode)
            case .browseRootNoVolumes:
                EmptyGuide(title: L10n.EmptyGuide.browseRootNoVolumesTitle) {
                    EmptyGuideTile(icon: IconKit.macSidebarBrowse)
                } detail: {
                    EmptyGuideBullet(icon: IconKit.macSidebarBrowse, text: L10n.EmptyGuide.browseRootVolumeFolders)
                    EmptyGuideBullet(icon: IconKit.toolbarRefresh, text: L10n.EmptyGuide.browseRootAddFolder)
                }
            }
        }
    }

    #Preview("Shared with me") {
        MacListGuideView(guide: .sharedWithMe)
            .frame(width: 900, height: 500)
            .background(Color.macCard)
    }

    #Preview("Menu guide") {
        MacListGuideView(guide: .favorites)
            .environment(\.showBrowse, SectionOpener {})
            .frame(width: 900, height: 500)
            .background(Color.macCard)
    }

    #Preview("Menu guide, narrow, dark") {
        MacListGuideView(guide: .offline)
            .environment(\.showBrowse, SectionOpener {})
            .frame(width: 520, height: 560)
            .background(Color.macCard)
            .preferredColorScheme(.dark)
    }

    #Preview("Browse root, unassigned") {
        MacListGuideView(guide: .browseRootUnassigned)
            .environment(\.showMacSharedWithMe, SectionOpener {})
            .frame(width: 900, height: 500)
            .background(Color.macCard)
    }

    #Preview("Browse root, no volumes, dark") {
        MacListGuideView(guide: .browseRootNoVolumes)
            .frame(width: 900, height: 500)
            .background(Color.macCard)
            .preferredColorScheme(.dark)
    }

    #Preview("Trash") {
        MacListGuideView(guide: .trash(retentionDays: 30))
            .frame(width: 900, height: 500)
            .background(Color.macCard)
    }
#endif
