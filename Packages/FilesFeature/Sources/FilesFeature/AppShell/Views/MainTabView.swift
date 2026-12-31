import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import FilesTransfers
import Localization
import SampleData
import SwiftUI

private enum Constants {
    /// Clearance so the floating upload bar rides above the tab bar rather than replacing it
    /// (a bottom `safeAreaInset` / `tabViewBottomAccessory` hides the Liquid Glass tab bar).
    static let barBottomClearance: CGFloat = 68
    /// Extra lift when a breadcrumb bar is also on screen (its height + `.safeAreaInset`
    /// spacing) so the upload bar rides above it, not over it.
    static let breadcrumbClearance: CGFloat = BrowseBreadcrumbBarMetrics.height + .space8
    static let toastTabBarClearance: CGFloat = 56
}

public struct MainTabView: View {
    @Bindable var store: StoreOf<MainTabFeature>
    @Environment(\.scenePhase) private var scenePhase
    /// Tabs whose content has actually been selected at least once. A non Browse `Tab` builds
    /// its `NavigationStack` off screen while the launch splash still covers the window, and
    /// UIKit lays that nav bar out at the wrong size and never revisits it (large title stuck
    /// inline until a manual tab switch forces a relayout: the NXTIOS-0018 bug class). Gating
    /// each tab's body on first selection defers the first layout pass to when the tab is
    /// actually on screen.
    @State private var visitedTabs: Set<MainTabFeature.Tab> = [.browse]
    @State private var offlinePhase = OfflineDownloadProgress.Phase.idle
    /// Mirrors `store.uploads.isActive` so list screens can reserve bottom inset for the bar.
    @Shared(.inMemory(UploadBarChrome.visibilityKey)) private var isUploadBarVisible = false
    /// The bar's real rendered height, measured below and read by list screens instead of a
    /// guessed constant so the clearance stays right under Dynamic Type.
    @Shared(.inMemory(UploadBarChrome.heightKey)) private var uploadBarHeight = UploadBarChrome.fallbackHeight
    /// Settings → "Show Tab Labels": titles under each tab icon (with the smaller glyph set),
    /// or the full size icons on their own.
    @AppStorage(AppStorageKeys.showTabLabels) private var shouldShowTabLabels = false
    /// Regular width (iPad) renders a `NavigationSplitView` sidebar; compact (iPhone, iPad
    /// narrow multitasking) keeps the bottom tab bar. Gated on size class, never device idiom.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var layoutSize = CGSize.zero
    @State private var browseOpener: SectionOpener
    @State private var offlineOpener: SectionOpener
    @State private var certificateOpener: SectionOpener

    public init(store: StoreOf<MainTabFeature>) {
        self.store = store
        _browseOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.browse)) })
        _offlineOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.downloads)) })
        _certificateOpener = State(initialValue: SectionOpener { store.send(.addCertificateRequested) })
    }

    public var body: some View {
        shell
            .environment(\.transferRing, transferRing)
            .resolvingScreen()
            .environment(\.layoutSize, layoutSize)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { layoutSize = $0 }
        #if os(macOS)
            .modifier(MacMainWindowChrome(store: store))
        #endif
            .overlay(alignment: .bottom) {
                if shouldShowTransferBars {
                    TransferStatusBars(store: store)
                        .background(
                            GeometryReader { proxy in
                                Color.clear
                                    .onAppear { setUploadBarHeight(proxy.size.height) }
                                    .onChange(of: proxy.size.height) { _, height in setUploadBarHeight(height) }
                            }
                        )
                        .padding(.horizontal, .space16)
                        // The bottom tab bar only exists on compact; on the iPad sidebar layout
                        // there's none to clear, so the bar rides on a normal bottom margin.
                        .padding(
                            .bottom,
                            (horizontalSizeClass == .regular ? .space16 : Constants.barBottomClearance) +
                                breadcrumbClearance
                        )
                        .transition(.dsSlide(from: .bottom))
                }
            }
            .animation(DSMotion.stateFade, value: offlinePhase.isFailure)
            .onOfflinePhaseChange(isInitial: true) { offlinePhase = $0 }
            .animation(DSMotion.stateFade, value: breadcrumbClearance)
            .onChange(of: shouldShowTransferBars) { _, visible in
                $isUploadBarVisible.withLock { $0 = visible }
            }
        #if os(macOS)
            .overlayPreferenceValue(MacTransferButtonAnchorKey.self) { anchors in
                MacTransferPanelLayer(
                    store: store,
                    buttonAnchors: anchors
                )
            }
        #else
            .overlay(alignment: .topTrailing) {
                Color.clear
                    .frame(width: .size48, height: .size48)
                    .padding(.top, .space16)
                    .allowsHitTesting(false)
                    .dsPopover(
                        isPresented: transfersShown(in: .regular),
                        attachmentAnchor: .point(.trailing),
                        toolbarItemID: AccessibilityIdentifiers.Transfers.ring
                    ) { transfersSheet }
            }
            .sheet(isPresented: transfersShown(in: .compact)) { transfersSheet }
        #endif
        #if os(iOS)
            .fileMover(
            isPresented: Binding(
                get: { !store.transfers.deviceExport.pendingExportURLs.isEmpty },
                set: { _ in }
            ),
            files: store.transfers.deviceExport.pendingExportURLs,
            onCompletion: { result in
                if case .success = result {
                    store.send(.transfers(.deviceExport(.exportFinished(didSave: true))))
                } else {
                    store.send(.transfers(.deviceExport(.exportFinished(didSave: false))))
                }
            },
            onCancellation: { store.send(.transfers(.deviceExport(.exportFinished(didSave: false)))) }
        )
        .keptFilesShareSheet(
            store.transfers.deviceExport.pendingExportURLs.isEmpty
                ? store.transfers.deviceExport.pendingShare
                : nil
        ) {
            store.send(.transfers(.deviceExport(.shareFinished)))
        }
        #endif
        .modifier(MainTabToasts(store: store, extraBottomInset: Constants.toastTabBarClearance))
        .dsToastHost(clearance: Constants.toastTabBarClearance)
        .featureToast(
            error: store.launchFolderChoice.errorMessage,
            success: store.launchFolderChoice.successMessage,
            extraBottomInset: Constants.toastTabBarClearance
        )
        .modifier(LaunchFolderAlerts(store: store.scope(
            state: \.launchFolderChoice,
            action: \.launchFolderChoice
        )))
        .featureToast(
            error: store.settings.account.accountChangeError,
            extraBottomInset: Constants.toastTabBarClearance
        )
        .environment(\.routesToastsToPane, true)
        .resolvingScreen()
        .onChange(of: store.selectedTab, initial: true) { _, tab in
            visitedTabs.insert(tab)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                store.send(.session(.sceneBecameActive))
            }
        }
        .task {
            // Switching accounts remounts this view via its `.id`, so this `.task` can fire
            // while the switch action is still reducing. Yield first so the send lands on the
            // next tick, never reentrantly during that action (TCA forbids reentrant sends).
            await Task.yield()
            await store.send(.task).finish()
        }
    }

    private func setUploadBarHeight(_ height: CGFloat) {
        guard height > 0, abs(height - uploadBarHeight) >= 1 else { return }
        $uploadBarHeight.withLock { $0 = height }
    }

    /// Only the offline sync failure floats; progress is the toolbar ring.
    private var shouldShowTransferBars: Bool {
        #if os(macOS)
            false
        #else
            horizontalSizeClass != .regular && offlinePhase.isFailure
        #endif
    }

    private var transferRing: TransferRing? {
        guard store.isTransferRingVisible || (horizontalSizeClass == .regular && store.transfers.transferSheet != nil)
        else { return nil }
        return TransferRing(
            activity: store.transferRingActivity,
            hasFailures: store.hasTransferFailures,
            failureLabel: store.isOfflineFailureVisible
                ? L10n.Offline.downloadFailed
                : L10n.ShareUpload.notificationAllFailedTitle,
            open: { store.send(.transfers(.transferSheetPresented(store.transferSheetEntry))) }
        )
    }

    #if os(iOS)
        private func transfersShown(in sizeClass: UserInterfaceSizeClass) -> Binding<Bool> {
            Binding(
                get: { horizontalSizeClass == sizeClass && store.transfers.transferSheet != nil },
                set: { if !$0 { store.send(.transfers(.transferSheetPresented(nil))) } }
            )
        }

        private var transfersSheet: some View {
            TransfersSheet(
                uploads: store.scope(state: \.uploads, action: \.uploads),
                downloads: store.scope(state: \.downloadQueue, action: \.downloadQueue),
                selected: store.transfers.transferSheet ?? store.transferSheetEntry,
                onSelect: { store.send(.transfers(.transferSheetPresented($0))) },
                onSignIn: { store.send(.transferSignInButtonTapped) },
                onAddCertificate: { store.send(.addCertificateRequested) },
                onReviewCertificate: { store.send(.certificateReviewRequested) },
                close: { store.send(.transfers(.transferSheetPresented(nil))) }
            )
        }
    #endif

    @ViewBuilder
    private var shell: some View {
        if horizontalSizeClass == .regular {
            splitView
        } else {
            tabs
        }
    }

    private var splitView: some View {
        #if os(macOS)
            MacMainShell(store: store)
        #else
            RegularMainShell(store: store)
        #endif
    }

    private func label(_ tab: MainTabFeature.Tab) -> some View {
        MainTabBarLabel(tab: tab, isSelected: store.selectedTab == tab, shouldShowTitle: shouldShowTabLabels)
    }

    private var tabs: some View {
        TabView(selection: Binding(
            get: { store.phoneTab },
            set: { store.send(.tabSelected($0)) }
        )) {
            Tab(value: MainTabFeature.Tab.browse) {
                MainTabSection(store: store, tab: .browse)
            } label: {
                label(.browse)
            }

            Tab(value: MainTabFeature.Tab.favorites) {
                if visitedTabs.contains(.favorites) {
                    MainTabSection(store: store, tab: .favorites)
                }
            } label: {
                label(.favorites)
            }

            Tab(value: MainTabFeature.Tab.shared) {
                if visitedTabs.contains(.shared) {
                    MainTabSection(store: store, tab: .shared)
                }
            } label: {
                label(.shared)
            }

            Tab(value: MainTabFeature.Tab.downloads) {
                if visitedTabs.contains(.downloads) {
                    MainTabSection(store: store, tab: .downloads)
                }
            } label: {
                label(.downloads)
                    .accessibilityValue(store.unseenOfflineFiles > 0 ? L10n.Offline.newFilesBadge : "")
            }
            .badge(store.unseenOfflineFiles)

            Tab(value: MainTabFeature.Tab.settings) {
                if visitedTabs.contains(.settings) {
                    MainTabSection(store: store, tab: .settings)
                }
            } label: {
                label(.settings)
            }
        }
        .tint(Color.primaryDS)
        .environment(\.deviceNetwork, store.session.network)
        .environment(\.showBrowse, browseOpener)
        .environment(\.showOffline, offlineOpener)
        .environment(\.addCertificate, certificateOpener)
        .environment(\.serverHost, store.browse.root.serverURL.host())
        // The tab bar caches its item views; without a fresh identity when the preference flips,
        // toggling labels off leaves the old titled items on screen. Rebuild on the toggle.
        // `visitedTabs` (MainTabView @State) and the store bound selection both survive it.
        .id(shouldShowTabLabels)
    }

    /// Room for the split view's `SplitDetailBreadcrumb` under the upload bar (none on iPhone,
    /// which shows no path).
    private var breadcrumbClearance: CGFloat {
        #if os(iOS)
            guard horizontalSizeClass == .regular else { return 0 }
        #endif
        return store.splitBreadcrumb == nil ? 0 : Constants.breadcrumbClearance
    }
}

#Preview {
    MainTabView(
        store: Store(
            initialState: MainTabFeature.State(
                serverURL: SampleServer.url,
                user: User.preview
            )
        ) {
            MainTabFeature()
        } withDependencies: {
            $0.filesClient = .previewValue
        }
    )
}
