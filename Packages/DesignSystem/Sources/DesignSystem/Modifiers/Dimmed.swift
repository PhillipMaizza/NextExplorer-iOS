import SwiftUI

private extension EnvironmentValues {
    @Entry var isInsideDimmedArea = false
}

struct DisabledDim: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isInsideDimmedArea) private var isInsideDimmedArea

    func body(content: Content) -> some View {
        content
            .opacity(isEnabled || isInsideDimmedArea ? 1 : Double.opacityDim)
            .animation(DSMotion.stateFade, value: isEnabled)
    }
}

public extension View {
    func regularDisabledDim() -> some View {
        modifier(DisabledDim())
    }

    func dsDimmed(_ isDimmed: Bool) -> some View {
        opacity(isDimmed ? Double.opacityHalf : 1)
            .environment(\.isInsideDimmedArea, isDimmed)
    }
}

#Preview("A disabled button dims once") {
    VStack(spacing: .space24) {
        InfoButton("Dims by itself.").disabled(true)
        InfoButton("Dims with its area.").disabled(true).dsDimmed(true)
    }
    .padding(.space24)
}
