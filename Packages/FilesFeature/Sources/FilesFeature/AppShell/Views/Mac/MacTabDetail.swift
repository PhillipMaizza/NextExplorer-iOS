#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesShared
    import FilesSupport
    import FilesTransfers
    import SampleData
    import SwiftUI

    /// The Mac split view's detail: the selected section. One split view whose detail swaps by
    /// section, so the sidebar and its toggle stay put.
    struct MacTabDetail: View {
        let store: StoreOf<MainTabFeature>
        @State private var inspectorReserve: CGFloat = .zero
        @State private var browseOpener: SectionOpener
        @State private var offlineOpener: SectionOpener
        @State private var certificateOpener: SectionOpener
        @State private var signInOpener: SectionOpener
        @State private var sharedWithMeOpener: SectionOpener
        @State private var enclosingFolderOpener: SectionOpener
        @State private var previousFolderOpener: SectionOpener
        @State private var retryFolderOpener: SectionOpener
        @State private var accessRulesOpener: SectionOpener

        init(store: StoreOf<MainTabFeature>) {
            self.store = store
            _browseOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.browse)) })
            _offlineOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.downloads)) })
            _certificateOpener = State(initialValue: SectionOpener { store.send(.addCertificateRequested) })
            _signInOpener = State(initialValue: SectionOpener { store.send(.transferSignInButtonTapped) })
            _sharedWithMeOpener = State(initialValue: SectionOpener { store.send(.sharedWithMeRequested) })
            _enclosingFolderOpener = State(initialValue: SectionOpener { store.send(.enclosingFolderRequested) })
            _previousFolderOpener = State(initialValue: SectionOpener { store.send(.backRequested) })
            _retryFolderOpener = State(initialValue: SectionOpener { store.send(.refreshMenuButtonTapped) })
            _accessRulesOpener = State(initialValue: SectionOpener {
                store.send(.settings(.macCategorySelected(.accessRules)))
            })
        }

        var body: some View {
            if store.selectedTab == .settings {
                MainTabSection(store: store, tab: store.selectedTab)
                    .notificationPane()
            } else {
                PaneCard(title: nil, subtitle: nil, reserve: inspectorReserve) {
                    MainTabSection(store: store, tab: store.selectedTab).padding(.horizontal, PaneInset.section)
                }
                .macFailureGuide(store.visibleFailureGuide)
                .macEmptyGuideOverlay()
                .notificationPane()
                .environment(\.showBrowse, browseOpener)
                .environment(\.showOffline, offlineOpener)
                .environment(\.addCertificate, certificateOpener)
                .environment(\.signInAgain, signInOpener)
                .environment(\.serverHost, store.browse.root.serverURL.host())
                .environment(\.deviceNetwork, store.session.network)
                .environment(\.showMacSharedWithMe, sharedWithMeOpener)
                .environment(\.showMacEnclosingFolder, enclosingFolderOpener)
                .environment(\.showMacPreviousFolder, previousFolderOpener)
                .environment(\.retryMacFolder, retryFolderOpener)
                .environment(\.showMacAccessRules, store.browse.root.isAdmin ? accessRulesOpener : nil)
                .onPreferenceChange(InspectorReserveKey.self) { reserve in
                    withAnimation(DSMotion.stateFade) { inspectorReserve = reserve }
                }
            }
        }
    }

    /// What the Mac split view adds over every section: the search panel's opener, the offline bar
    /// beside the sidebar, the transfers button and the window's Upload, Refresh and Search.
    struct MacSplitChrome: ViewModifier {
        let store: StoreOf<MainTabFeature>
        /// Where the sidebar ends, so the offline bar and the toolbar's controls start beside it.
        let sidebarWidth: CGFloat
        var isSidebarCompact = false
        let toggleSidebar: () -> Void

        @State private var topInset: CGFloat = 0
        @State private var isFullScreen = false
        @State private var windowWidth: CGFloat = 0
        @FocusedValue(\.uploadToVisibleFolder) private var upload
        @FocusedValue(\.refreshVisibleScreen) private var refresh
        @FocusedValue(\.sharedSegment) private var sharedSegment
        @FocusedValue(\.openInspector) private var openInspector
        @FocusedValue(\.topBarSearchText) private var searchText
        @FocusedValue(\.closeInspector) private var closeInspector
        @Environment(\.locale) private var locale

        func body(content: Content) -> some View {
            content
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
                .overlay(alignment: .top) {
                    if !isFullScreen {
                        topBar
                            .frame(height: topInset)
                            .offset(y: -topInset)
                    }
                }
                .background { MacFullScreenReader(isFullScreen: $isFullScreen) }
                .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded() } action: { windowWidth = $0 }
                .plainToolbarItem(placement: .primaryAction) {
                    if isFullScreen {
                        topBar.frame(width: MacTopBar.fullScreenWidth(window: windowWidth))
                    } else {
                        Color.clear
                            .frame(width: .borderWidthHairline, height: .borderWidthHairline)
                            .accessibilityHidden(true)
                    }
                }
                .toolbar(removing: .title)
                .toolbarBackground(Color.regularChrome, for: .windowToolbar)
                .toolbarBackground(isFullScreen ? .visible : .hidden, for: .windowToolbar)
        }

        private var downloads: MacDownloadsActivity? {
            guard store.showsDownloadActivity else { return nil }
            let activity = DownloadActivity(store: store, locale: locale)
            return MacDownloadsActivity(
                progress: activity.ringProgress,
                hasFailures: activity.hasFailures,
                failureTitle: activity.failureTitle,
                open: activity.showAll
            )
        }

        private var topBar: some View {
            MacTopBar(
                canGoBack: store.canGoBack,
                canGoForward: store.canGoForward,
                canGoUp: store.canGoUp,
                isTrashSelected: store.selectedTab == .trash,
                downloads: downloads,
                onBack: { store.send(.backRequested) },
                onForward: { store.send(.forwardRequested) },
                onEnclosingFolder: { store.send(.enclosingFolderRequested) },
                onSpotlight: { store.send(.spotlightOpened) },
                onTitleBarDoubleClick: { store.send(.titleBarDoubleClicked) },
                sidebarWidth: sidebarWidth,
                isFullScreen: isFullScreen,
                isSidebarCompact: isSidebarCompact,
                toggleSidebar: toggleSidebar,
                refresh: refresh,
                searchText: searchText,
                actions: MacWindowActions(
                    upload: upload,
                    refresh: nil,
                    isShared: sharedSegment != nil,
                    openInspector: openInspector,
                    closeInspector: closeInspector,
                    uploads: store.uploads.isBarVisible
                        ? MacUploadsActivity(
                            progress: store.uploads.isActive ? store.uploads.overallProgress ?? .zero : nil,
                            failedCount: store.uploads.failedCount,
                            open: { store.send(.transfers(.transferSheetPresented(.uploads))) }
                        )
                        : nil
                )
            )
        }
    }

    #Preview("Split chrome") {
        NavigationStack {
            Text(verbatim: "Section")
                .frame(width: 600, height: 300)
        }
        .modifier(MacSplitChrome(
            store: Store(initialState: MainTabFeature.State(
                serverURL: SampleServer.cloudURL,
                user: User.preview
            )) { MainTabFeature() },
            sidebarWidth: SidebarWidth.ideal,
            toggleSidebar: {}
        ))
    }

    #Preview("Browse") {
        MacTabDetail(store: Store(initialState: MainTabFeature.State(
            serverURL: SampleServer.cloudURL,
            user: User.preview
        )) { MainTabFeature() } withDependencies: {
            $0.filesClient = .previewValue
        })
        .frame(width: 700, height: 400)
    }
#endif
