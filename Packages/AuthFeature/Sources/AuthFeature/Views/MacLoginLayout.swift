import DesignSystem
import SwiftUI

enum MacLoginShellMetrics {
    static let windowPadding: CGFloat = .space16
}

private enum Constants {
    #if os(macOS)
        static let cardPadding: CGFloat = .space40
        static let contentMaxWidth: CGFloat = FormSheetMetrics.width
    #else
        static let sidebarMinWidth: CGFloat = 1100
        static let cardPadding: CGFloat = .space24
        static let contentMaxWidth: CGFloat = LoginCard.width
    #endif
}

#if os(macOS)
    struct MacLoginLayout<Pages: View>: View {
        let currentPage: LoginFormFeature.Page
        let isDiagnosticsOffered: Bool
        let onStepSelected: (LoginFormFeature.Page) -> Void
        let onServerInfoTapped: () -> Void
        let onDiagnosticsTapped: () -> Void
        @ViewBuilder let pages: () -> Pages

        var body: some View {
            MacLoginShell {
                MacLoginSidebar(
                    currentPage: currentPage,
                    isDiagnosticsOffered: isDiagnosticsOffered,
                    onStepSelected: onStepSelected,
                    onServerInfoTapped: onServerInfoTapped,
                    onDiagnosticsTapped: onDiagnosticsTapped
                )
            } content: {
                pages().macLoginColumn()
            }
        }
    }
#endif

enum LoginCardKeyboard {
    case lifts
    case staysPut

    var ignoredRegions: SafeAreaRegions {
        switch self {
        case .staysPut: .keyboard
        case .lifts: []
        }
    }
}

struct MacLoginShell<Sidebar: View, Content: View>: View {
    var cardKeyboard = LoginCardKeyboard.lifts
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: .zero) {
            sidebar()
            content()
                .regularCard()
                .padding(MacLoginShellMetrics.windowPadding)
                .ignoresSafeArea(cardKeyboard.ignoredRegions)
        }
        #if os(macOS)
        .ignoresSafeArea(edges: .top)
        .background(Color.regularChrome.ignoresSafeArea())
        .toolbar(removing: .title)
        .toolbarBackground(.hidden, for: .windowToolbar)
        #else
        .background(Color.regularChrome.ignoresSafeArea())
        #endif
    }
}

#if os(iOS)
    enum LoginWidth {
        case roomForSidebar
        case narrow

        init(_ size: CGSize) {
            self = size.width >= Constants.sidebarMinWidth ? .roomForSidebar : .narrow
        }
    }

    extension View {
        func tracksLoginWidth(_ width: Binding<LoginWidth>) -> some View {
            onGeometryChange(for: LoginWidth.self, of: { LoginWidth($0.size) }) { width.wrappedValue = $0 }
        }
    }
#endif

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
