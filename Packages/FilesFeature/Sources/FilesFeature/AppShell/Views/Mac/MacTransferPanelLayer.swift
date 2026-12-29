#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import FilesTransfers
    import Localization
    import SampleData
    import SwiftUI

    private enum Metrics {
        static let notificationWidth: CGFloat = 360
        static let notificationHeight: CGFloat = 150
        static let notificationInset: CGFloat = .space48
        static let flightShadowRadius: CGFloat = .size24
        static let flightShadowOpacity: Double = .opacityTint
    }

    struct MacTransferButtonAnchorKey: PreferenceKey {
        static var defaultValue: [TransferQueue: Anchor<CGRect>] {
            [:]
        }

        static func reduce(
            value: inout [TransferQueue: Anchor<CGRect>],
            nextValue: () -> [TransferQueue: Anchor<CGRect>]
        ) {
            value.merge(nextValue()) { $1 }
        }
    }

    extension View {
        func macTransferButtonAnchor(_ queue: TransferQueue) -> some View {
            anchorPreference(key: MacTransferButtonAnchorKey.self, value: .bounds) { [queue: $0] }
        }
    }

    struct MacTransferPanelLayer: View {
        let store: StoreOf<MainTabFeature>
        let buttonAnchors: [TransferQueue: Anchor<CGRect>]

        @Environment(\.colorScheme) private var colorScheme
        @FocusedValue(\.uploadToVisibleFolder) private var uploadHere
        @Environment(\.locale) private var locale

        private var activity: DownloadActivity {
            DownloadActivity(store: store, locale: locale)
        }

        private var isShown: Bool {
            store.transfers.transferSheet != nil
        }

        var body: some View {
            GeometryReader { proxy in
                ZStack {
                    if isShown {
                        Color.black.opacity(MacPeekMetrics.scrimOpacity(for: colorScheme))
                            .ignoresSafeArea()
                            .onTapGesture(perform: dismiss)
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                    switch store.transfers.transferSheet {
                    case .uploads:
                        UploadsView(
                            store: store.scope(state: \.uploads, action: \.uploads),
                            close: dismiss,
                            onUploadMore: uploadHere.map { upload in { upload() } }
                        )
                        .transition(transition(.uploads, isActive: store.uploads.isActive, in: proxy))
                    case .downloads:
                        DownloadQueueView(
                            store: store.scope(state: \.downloadQueue, action: \.downloadQueue),
                            close: dismiss,
                            activity: activity.queueActivity
                        )
                        .transition(transition(.downloads, isActive: activity.isActive, in: proxy))
                    case nil:
                        EmptyView()
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .allowsHitTesting(isShown)
            .animation(isShown ? DSMotion.sheetPresent : DSMotion.sheetDismiss, value: isShown)
        }

        private func dismiss() {
            store.send(.transfers(.transferSheetPresented(nil)))
        }

        private func transition(_ queue: TransferQueue, isActive: Bool, in proxy: GeometryProxy) -> AnyTransition {
            guard let target = target(queue, isActive: isActive, in: proxy) else {
                return .scale(scale: MacPeekMetrics.zoomScale).combined(with: .opacity)
            }
            return AnyTransition(PanelMorph(
                offset: CGSize(width: target.midX - proxy.size.width / 2, height: target.midY - proxy.size.height / 2),
                scale: target.width / MacTransferQueueMetrics.width
            ))
        }

        private func target(_ queue: TransferQueue, isActive: Bool, in proxy: GeometryProxy) -> CGRect? {
            if isActive, !store.transfers.closedTransfers.contains(queue) {
                return CGRect(
                    x: proxy.size.width - Metrics.notificationInset - Metrics.notificationWidth,
                    y: proxy.size.height - Metrics.notificationInset - Metrics.notificationHeight,
                    width: Metrics.notificationWidth,
                    height: Metrics.notificationHeight
                )
            }
            return buttonAnchors[queue].map { proxy[$0] }
        }
    }

    private struct PanelMorph: Transition {
        let offset: CGSize
        let scale: CGFloat

        func body(content: Content, phase: TransitionPhase) -> some View {
            content
                .scaleEffect(phase.isIdentity ? 1 : scale)
                .opacity(phase.isIdentity ? 1 : 0)
                .shadow(
                    color: .black.opacity(phase.isIdentity ? 0 : Metrics.flightShadowOpacity),
                    radius: phase.isIdentity ? 0 : Metrics.flightShadowRadius,
                    y: Metrics.flightShadowRadius / 2
                )
                .offset(y: phase.isIdentity ? 0 : offset.height)
                .animation(DSMotion.arcAlong, value: phase.isIdentity)
                .offset(x: phase.isIdentity ? 0 : offset.width)
                .animation(DSMotion.arcAcross, value: phase.isIdentity)
        }
    }

    #Preview("Uploads panel") {
        var state = MainTabFeature.State(
            serverURL: SampleServer.cloudURL,
            user: User.preview
        )
        state.transfers.transferSheet = .uploads
        return Color.regularChrome
            .overlay {
                MacTransferPanelLayer(
                    store: Store(initialState: state) { MainTabFeature() },
                    buttonAnchors: [:]
                )
            }
            .frame(width: 1000, height: 700)
    }
#endif
