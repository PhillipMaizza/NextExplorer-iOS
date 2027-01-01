import SwiftUI

private enum LargeFieldConstants {
    static let shape = RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
}

public extension View {
    func regularLargeField(isFocused: Bool, isInvalid: Bool = false) -> some View {
        textFieldStyle(.plain)
            .type(.body1(.regular))
            .padding(.horizontal, .space16)
        #if os(macOS)
            .regularMinHeight(.xxLarge)
        #else
            .frame(minHeight: .size48)
        #endif
            .background(LargeFieldConstants.shape.fill(Color.regularField))
            .overlay(
                LargeFieldConstants.shape.strokeBorder(
                    macLargeFieldBorder(isFocused: isFocused, isInvalid: isInvalid),
                    lineWidth: isFocused || isInvalid ? .borderWidthFocused : .borderWidthHairline
                )
            )
            .focusEffectDisabled()
            .animation(DSMotion.quickFade, value: isFocused)
            .animation(DSMotion.stateFade, value: isInvalid)
    }
}

private func macLargeFieldBorder(isFocused: Bool, isInvalid: Bool) -> Color {
    if isInvalid {
        return .negative
    }
    return isFocused ? .accentText : .regularLine
}

#Preview("Large field states") {
    @Previewable @State var text = "Sample"
    VStack(spacing: .space12) {
        TextField("Idle", text: $text).regularLargeField(isFocused: false)
        TextField("Focused", text: $text).regularLargeField(isFocused: true)
        TextField("Invalid", text: $text).regularLargeField(isFocused: false, isInvalid: true)
    }
    .padding(.space24)
    .background(Color.regularCard)
}
