import DesignSystem
import SwiftUI

public extension View {
    func paneContentInset() -> some View {
        #if os(iOS)
            modifier(PaneContentInset())
        #else
            self
        #endif
    }
}

#if os(iOS)
    private struct PaneContentInset: ViewModifier {
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            content
                .padding(.horizontal, isRegularLayout ? PaneInset.section : .zero)
                .background((isRegularLayout ? Color.regularCard : .clear).ignoresSafeArea())
        }
    }
#endif
