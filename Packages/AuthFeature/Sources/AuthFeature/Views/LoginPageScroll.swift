import DesignSystem
import SwiftUI

struct LoginPageScroll<Content: View>: View {
    let isEmbedded: Bool
    let horizontalSizeClass: UserInterfaceSizeClass?
    @ViewBuilder let content: () -> Content
    @State private var scrollHeight: CGFloat = 0

    var body: some View {
        if isEmbedded {
            content()
        } else {
            ScrollView {
                content()
                    .frame(minHeight: horizontalSizeClass == .compact ? scrollHeight : nil)
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { scrollHeight = $0 }
            .scrollDismissesKeyboard(.immediately)
            .background { LoginPageSurface() }
        }
    }
}

#Preview("Page") {
    LoginPageScroll(isEmbedded: false, horizontalSizeClass: .compact) {
        Text(verbatim: "Sign in")
            .padding(.space24)
    }
}

#Preview("Embedded") {
    LoginPageScroll(isEmbedded: true, horizontalSizeClass: .regular) {
        Text(verbatim: "Sign in")
            .padding(.space24)
    }
}
