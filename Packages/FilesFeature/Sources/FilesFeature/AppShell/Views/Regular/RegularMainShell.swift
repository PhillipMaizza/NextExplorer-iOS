#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import SampleData
    import SwiftUI

    private enum Metrics {
        static let contentMinWidth: CGFloat = 600
    }

    struct RegularMainShell: View {
        @Bindable var store: StoreOf<MainTabFeature>
        @State private var isRailChosen: Bool?
        @State private var browseOpener: SectionOpener
        @State private var offlineOpener: SectionOpener
        @State private var certificateOpener: SectionOpener
        @State private var signInOpener: SectionOpener
        @Environment(\.layoutSize) private var layoutSize

        init(store: StoreOf<MainTabFeature>) {
            self.store = store
            _browseOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.browse)) })
            _offlineOpener = State(initialValue: SectionOpener { store.send(.tabSelected(.downloads)) })
            _certificateOpener = State(initialValue: SectionOpener { store.send(.addCertificateRequested) })
            _signInOpener = State(initialValue: SectionOpener { store.send(.transferSignInButtonTapped) })
        }

        private var canFitSidebar: Bool {
            layoutSize.width - SidebarWidth.ideal >= Metrics.contentMinWidth
        }

        private var canFitInspectorBesideSidebar: Bool {
            layoutSize.width - SidebarWidth.ideal - InspectorMetrics.reserve >= Metrics.contentMinWidth
        }

        private var isInspectorCrowding: Bool {
            store.isInspectorOpen && !canFitInspectorBesideSidebar
        }

        private var isRail: Bool {
            isInspectorCrowding || (isRailChosen ?? !canFitSidebar)
        }

        private var sidebarToggle: SidebarToggle {
            SidebarToggle(toggle: toggleSidebar)
        }

        private func toggleSidebar() {
            guard isInspectorCrowding else {
                isRailChosen = !isRail
                return
            }
            store.send(.closeInspectorRequested)
            isRailChosen = false
        }

        var body: some View {
            HStack(spacing: .zero) {
                MainTabSidebar(store: store)
                    .environment(\.isSidebarRail, isRail)
                    .environment(\.sidebarToggle, sidebarToggle)
                    .padding(.trailing, .space16)
                    .frame(width: isRail ? SidebarRail.width : SidebarWidth.ideal)
                    .overlay(alignment: .topTrailing) {
                        if !isRail {
                            SidebarToggleButton(toggle: sidebarToggle)
                                .frame(height: PaneBarMetrics.midline * 2)
                                .padding(.top, PaneBarMetrics.top)
                                .padding(.trailing, .space8)
                        }
                    }
                PaneCard(title: nil, subtitle: nil, reserve: store.isInspectorOpen ? InspectorMetrics.reserve : .zero) {
                    MainTabSection(store: store, tab: store.selectedTab)
                        .environment(\.isSplitViewDetail, true)
                        .environment(\.showBrowse, browseOpener)
                        .environment(\.showOffline, offlineOpener)
                        .environment(\.addCertificate, certificateOpener)
                        .environment(\.signInAgain, signInOpener)
                        .environment(\.serverHost, store.browse.root.serverURL.host())
                        .environment(\.deviceNetwork, store.session.network)
                }
                .notificationPane()
                .padding(.top, PaneBarMetrics.top)
            }
            .regularChromeBackground()
            .regularPalette()
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .modifier(TipJarPresentation(store: store.scope(state: \.settings, action: \.settings)))
            .sheet(item: $store.scope(
                state: \.macPrompt?.goToFolder,
                action: \.macPrompt.goToFolder
            )) { folderStore in
                RegularGoToFolderSheet(
                    store: folderStore,
                    onGo: { store.send(.goToFolderRequested($0)) },
                    onCancel: { store.send(.goToFolderDismissed) }
                )
            }
            .focusedSceneValue(\.toggleSidebar, FocusedMenuAction(perform: toggleSidebar))
            .animation(DSMotion.paneResize, value: isRail)
            .animation(DSMotion.paneResize, value: store.isInspectorOpen)
            .onChange(of: canFitSidebar) { isRailChosen = nil }
            .onChange(of: isInspectorCrowding) { _, isCrowding in
                if isCrowding {
                    isRailChosen = true
                }
            }
        }
    }

    @MainActor
    private func previewShell(selectedTab: MainTabFeature.Tab, size: CGSize) -> some View {
        var state = MainTabFeature.State(
            serverURL: SampleServer.cloudURL,
            user: User.preview
        )
        state.selectedTab = selectedTab
        let store = Store(initialState: state) { MainTabFeature() } withDependencies: {
            $0.filesClient = .previewValue
        }
        return RegularMainShell(store: store)
            .environment(\.layoutSize, size)
            .environment(\.screen, .padLandscape)
            .frame(width: size.width, height: size.height)
    }

    #Preview("Landscape, Trash") {
        previewShell(selectedTab: .trash, size: CGSize(width: 1180, height: 820))
    }

    #Preview("Portrait, rail") {
        previewShell(selectedTab: .downloads, size: CGSize(width: 820, height: 1180))
    }
#endif
