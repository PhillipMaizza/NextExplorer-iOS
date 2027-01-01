#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSpotlight
    import FilesSupport
    import SampleData
    import SwiftUI

    private enum Metrics {
        static let contentMinWidth: CGFloat = 360
    }

    struct MacMainShell: View {
        let store: StoreOf<MainTabFeature>
        @AppStorage(AppStorageKeys.macSidebarCompact) private var isSidebarCompact = false
        @AppStorage(AppStorageKeys.macSidebarWidth) private var expandedWidth = Double(SidebarWidth.ideal)
        @State private var dragStartWidth: CGFloat?
        @State private var liveWidth: CGFloat?
        @State private var inspectorReserve: CGFloat = .zero
        @State private var windowWidth: CGFloat = .zero
        @State private var sidebarDisplay: SidebarDisplay?
        @Environment(\.controlActiveState) private var controlActiveState
        @Environment(\.layoutDirection) private var layoutDirection

        private var isSqueezed: Bool {
            inspectorReserve > .zero && windowWidth - expandedWidth - inspectorReserve < Metrics.contentMinWidth
        }

        private func settledDisplay(isSqueezed: Bool) -> SidebarDisplay {
            .settled(isSqueezed: isSqueezed, isCompact: isSidebarCompact)
        }

        private var isRailShown: Bool {
            (sidebarDisplay ?? settledDisplay(isSqueezed: isSqueezed)).isRail
        }

        private var sidebarWidth: CGFloat {
            isRailShown ? SidebarRail.width : liveWidth ?? expandedWidth
        }

        private var detailInset: CGFloat {
            isSidebarCompact || sidebarDisplay == .squeezedToRail ? SidebarRail.width : liveWidth ?? expandedWidth
        }

        var body: some View {
            ZStack(alignment: .leading) {
                MacTabDetail(store: store)
                    .environment(\.isSplitViewDetail, true)
                    .padding(.leading, detailInset)
                MainTabSidebar(store: store)
                    .environment(\.isSidebarRail, isRailShown)
                    .frame(width: sidebarWidth)
                    .frame(maxHeight: .infinity)
                    .regularChromeBackground()
                    .overlay(alignment: .trailing) { resizeHandle }
            }
            .regularChromeBackground()
            .onKeyPress(.escape) {
                guard store.settings.account.accountPanel.isOpen else { return .ignored }
                closeAccountPanel()
                return .handled
            }
            .onChange(of: controlActiveState) { _, state in
                if state != .key {
                    closeAccountPanel()
                }
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { windowWidth = $0 }
            .onPreferenceChange(InspectorReserveKey.self) { inspectorReserve = $0 }
            .onChange(of: isSqueezed) { _, squeezed in
                closeAccountPanel()
                withAnimation(DSMotion.listDiff) { sidebarDisplay = settledDisplay(isSqueezed: squeezed) }
            }
            .overlay(alignment: .bottom) {
                SplitDetailBreadcrumb(breadcrumb: store.splitBreadcrumb) { store.send($0) }
                    .padding(.leading, detailInset)
            }
            .onAppear {
                sidebarDisplay = settledDisplay(isSqueezed: isSqueezed)
            }
            .onChange(of: isSidebarCompact) {
                closeAccountPanel()
                withAnimation(DSMotion.listDiff) { sidebarDisplay = settledDisplay(isSqueezed: isSqueezed) }
            }
            .platformAccentTint()
            .modifier(MacSplitChrome(
                store: store,
                sidebarWidth: sidebarWidth,
                isSidebarCompact: isRailShown,
                toggleSidebar: toggleSidebar
            ))
            .overlay(alignment: .bottomLeading) { accountPanelOverlay }
            .macPeekHosting()
            .overlay {
                if let spotlightStore = store.scope(
                    state: \.macPrompt?.spotlight,
                    action: \.macPrompt.presented.spotlight
                ) {
                    SpotlightView(store: spotlightStore)
                }
            }
            .animation(DSMotion.stateFade, value: store.macPrompt?.is(\.spotlight) == true)
            .focusedSceneValue(\.toggleMacSidebar, ToggleSidebarAction(perform: toggleSidebar))
        }

        private func closeAccountPanel() {
            guard store.settings.account.accountPanel.isOpen else { return }
            store.send(.settings(.account(.accountPanelChanged(.closed))))
        }

        private func toggleSidebar() {
            isSidebarCompact.toggle()
        }

        private var accountPanelOverlay: some View {
            ZStack(alignment: .bottomLeading) {
                if store.settings.account.accountPanel.isOpen {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { closeAccountPanel() }
                        .ignoresSafeArea()
                        .accessibilityHidden(true)
                    MacAccountPanel(store: store.scope(state: \.settings, action: \.settings)) {
                        closeAccountPanel()
                    }
                    .padding(MacAccountPanel.padding(isRail: isRailShown))
                    .transition(
                        .scale(scale: SidebarWidth.panelAppearScale, anchor: .bottomLeading)
                            .combined(with: .opacity)
                    )
                }
            }
            .animation(DSMotion.pop, value: store.settings.account.accountPanel.isOpen)
        }

        private var resizeHandle: some View {
            Color.clear
                .frame(width: SidebarWidth.handle)
                .contentShape(Rectangle())
                .pointerStyle(.columnResize)
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { value in
                            let start = dragStartWidth ?? sidebarWidth
                            dragStartWidth = start
                            resize(to: start + (layoutDirection == .rightToLeft ? -1 : 1) * value.translation.width)
                        }
                        .onEnded { _ in
                            if let liveWidth, !isSidebarCompact {
                                expandedWidth = liveWidth
                            }
                            liveWidth = nil
                            dragStartWidth = nil
                        }
                )
                .accessibilityHidden(true)
        }

        private func resize(to proposed: CGFloat) {
            let collapses = proposed < SidebarWidth.collapseThreshold
            if collapses != isSidebarCompact {
                isSidebarCompact = collapses
            }
            if !collapses {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    liveWidth = min(max(proposed, SidebarWidth.min), SidebarWidth.max)
                }
            }
        }
    }

    public struct ToggleSidebarAction {
        let perform: () -> Void

        public func callAsFunction() {
            perform()
        }
    }

    public extension FocusedValues {
        @Entry var toggleMacSidebar: ToggleSidebarAction?
    }

    #Preview("Main window") {
        MacMainShell(store: Store(initialState: MainTabFeature.State(
            serverURL: SampleServer.cloudURL,
            user: User.preview
        )) { MainTabFeature() } withDependencies: {
            $0.filesClient = .previewValue
        })
        .frame(width: 1100, height: 700)
    }
#endif
