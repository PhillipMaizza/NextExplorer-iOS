import SwiftUI

private enum LargeFieldConstants {
    #if os(macOS)
        static let shape = RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
    #else
        static let shape = RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
    #endif
}

public extension View {
    func regularLargeField(isFocused: Bool, isInvalid: Bool = false) -> some View {
        textFieldStyle(.plain)
        #if os(macOS)
            .type(.body1(.regular))
        #else
            .type(.body2(.regular))
        #endif
            .padding(.horizontal, .space16)
            .invalidFieldMark(isShown: isInvalid, trailing: .space16)
        #if os(macOS)
            .regularMinHeight(.xxLarge)
        #else
            .frame(minHeight: .size48)
        #endif
            .background(LargeFieldConstants.shape.fill(Color.regularField))
            .fieldOutline(
                FieldState(isFocused: isFocused, isInvalid: isInvalid),
                in: LargeFieldConstants.shape
            )
            .focusEffectDisabled()
            .animation(DSMotion.quickFade, value: isFocused)
            .animation(DSMotion.stateFade, value: isInvalid)
    }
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
