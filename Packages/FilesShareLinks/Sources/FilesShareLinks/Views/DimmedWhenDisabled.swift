import DesignSystem
import SwiftUI

private struct DimmedWhenDisabled: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.opacity(isEnabled ? 1 : .opacityDim)
    }
}

extension View {
    func dimmedWhenDisabled() -> some View {
        modifier(DimmedWhenDisabled())
    }
}
