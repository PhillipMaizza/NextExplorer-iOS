import ComposableArchitecture
import DesignSystem
import SwiftUI

private enum Constants {
    static let windowPadding: CGFloat = .space16
    #if os(macOS)
        static let cardPadding: CGFloat = .space40
        static let contentMaxWidth: CGFloat = MacFormSheetMetrics.width
    #else
        static let cardPadding: CGFloat = .space24
        static let contentMaxWidth: CGFloat = LoginCard.width
    #endif
}

#if os(macOS)
    struct MacLoginLayout<Pages: View>: View {
        let store: StoreOf<LoginFormFeature>
        let hasStepsSidebar: Bool
        @ViewBuilder let pages: () -> Pages

        var body: some View {
            if hasStepsSidebar {
                MacLoginShell {
                    MacLoginSidebar(store: store)
                } content: {
                    pages().macLoginColumn()
                }
            } else {
                VStack(spacing: .zero) {
                    pages().macLoginColumn()
                    MacLoginFooterLinks(store: store)
                        .padding(.horizontal, Constants.cardPadding)
                        .padding(.bottom, .space16)
                }
                .background(Color.macCard.ignoresSafeArea())
                .toolbar(removing: .title)
                .toolbarBackground(.hidden, for: .windowToolbar)
            }
        }
    }
#endif

struct MacLoginShell<Sidebar: View, Content: View>: View {
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: .zero) {
            sidebar()
            content()
                .macCard()
                .padding(Constants.windowPadding)
        }
        #if os(macOS)
        .ignoresSafeArea(edges: .top)
        .background(Color.macChrome.ignoresSafeArea())
        .toolbar(removing: .title)
        .toolbarBackground(.hidden, for: .windowToolbar)
        #else
        .background(Color.macChrome.ignoresSafeArea())
        #endif
    }
}

extension View {
    func macLoginColumn() -> some View {
        defaultScrollAnchor(.center)
            .frame(maxWidth: Constants.contentMaxWidth)
            .padding(.horizontal, Constants.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview("Shell") {
    MacLoginShell {
        Color.clear.frame(width: 300)
    } content: {
        Color.clear.macLoginColumn()
    }
    .frame(width: 900, height: 600)
}
