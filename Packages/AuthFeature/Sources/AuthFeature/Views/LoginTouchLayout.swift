#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import SwiftUI

    private enum Constants {
        static let windowPadding: CGFloat = .space16
    }

    struct LoginTouchLayout<Pages: View>: View {
        let store: StoreOf<LoginFormFeature>
        let onClose: (() -> Void)?
        @ViewBuilder let pages: () -> Pages
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        @State private var width = LoginWidth.roomForSidebar

        var body: some View {
            Group {
                if horizontalSizeClass != .regular {
                    phone
                } else {
                    switch width {
                    case .roomForSidebar: sidebar
                    case .narrow: band
                    }
                }
            }
            .background(Color.macChrome.ignoresSafeArea())
            .tracksLoginWidth($width)
        }

        private var phone: some View {
            Group {
                if #available(iOS 26, *) {
                    pages()
                        .safeAreaBar(edge: .top, spacing: .zero) { topBar }
                } else {
                    pages()
                        .safeAreaInset(edge: .top, spacing: .zero) {
                            topBar.background(.bar)
                        }
                }
            }
            .environment(\.macInsetFill, .macSegment)
        }

        private var topBar: some View {
            LoginPhoneTopBar(store: store, onClose: onClose)
        }

        private var sidebar: some View {
            MacLoginShell {
                MacLoginSidebar(store: store)
            } content: {
                pages()
                    .macLoginColumn()
                    .overlay(alignment: .topTrailing) { closeButton }
            }
        }

        private var band: some View {
            VStack(spacing: .zero) {
                LoginStepBand(store: store, onClose: onClose)
                pages()
                    .macLoginColumn()
                    .macCard()
                    .padding(.horizontal, Constants.windowPadding)
                MacLoginFooterLinks(store: store)
                    .environment(\.loginFooterAxis, .horizontal)
                    .padding(.vertical, .space8)
            }
        }

        @ViewBuilder
        private var closeButton: some View {
            if let onClose {
                LoginCloseButton(action: onClose)
                    .padding(.space12)
            }
        }
    }

    #Preview("iPhone") {
        LoginTouchLayout(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
            onClose: nil
        ) {
            Color.macCard
        }
    }

    #Preview("iPad, Add Account") {
        LoginTouchLayout(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
            onClose: {}
        ) {
            Color.macCard
        }
        .environment(\.horizontalSizeClass, .regular)
    }
#endif
