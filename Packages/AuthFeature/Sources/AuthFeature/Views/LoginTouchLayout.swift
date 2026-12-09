#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import SwiftUI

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
                    case .roomForSidebar: shell(MacLoginSidebar(store: store))
                    case .narrow: shell(LoginStepRail(store: store))
                    }
                }
            }
            .background(Color.regularChrome.ignoresSafeArea())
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
            .environment(\.regularInsetFill, .regularSegment)
            .environment(\.loginPageGlow, onClose == nil ? .accent : .none)
        }

        private var topBar: some View {
            LoginPhoneTopBar(store: store, onClose: onClose)
        }

        private func shell(_ rail: some View) -> some View {
            MacLoginShell {
                rail
            } content: {
                pages()
                    .macLoginColumn()
            }
        }
    }

    #Preview("iPhone") {
        LoginTouchLayout(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
            onClose: nil
        ) {
            Color.regularCard
        }
    }

    #Preview("iPhone, Add Account") {
        LoginTouchLayout(
            store: Store(initialState: LoginFormFeature.State()) { LoginFormFeature() },
            onClose: {}
        ) {
            Color.regularCard
        }
    }
#endif
