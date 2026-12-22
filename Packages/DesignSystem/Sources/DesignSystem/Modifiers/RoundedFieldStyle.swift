import SwiftUI

private struct RoundedFieldModifier: ViewModifier {
    var height: CGFloat
    let isFocused: Bool
    let isBordered: Bool
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        // Search fields sit on the gray page, where the white fill alone separates them,
        // so they opt out of the border entirely (matches the system search field).
        if isBordered {
            field(content, in: shape).fieldOutline(FieldState(isFocused: isFocused, isInvalid: false), in: shape)
                .animation(DSMotion.quickFade, value: isFocused)
        } else {
            field(content, in: shape)
        }
    }

    private func field(_ content: Content, in shape: some Shape) -> some View {
        content
            .textFieldStyle(.plain)
            .padding(.horizontal, .space12)
            .frame(height: height)
            .background(shape.fill(Color.backgroundSecondary))
    }
}

public extension View {
    /// The one field treatment for every text/secure field outside a native alert: a fixed
    /// `.radiusControl` corner, a white `backgroundSecondary` fill, a hairline `fieldBorder`
    /// border, 48pt tall by default. Pass `isFocused` to light the border with the accent while
    /// the field is first responder. Pass `bordered: false` for a search field on the gray page,
    /// where the fill alone separates it and no border reads more like the system search field.
    /// Login's labelled `DSFieldContainer` is the deliberate exception. Pass `cornerRadius` to
    /// override the default `.radiusControl` (search fields pass `.radiusSearchField`).
    func roundedFieldStyle(
        height: CGFloat = .size48,
        isFocused: Bool = false,
        isBordered: Bool = true,
        cornerRadius: CGFloat = .radiusControl
    ) -> some View {
        modifier(RoundedFieldModifier(
            height: height,
            isFocused: isFocused,
            isBordered: isBordered,
            cornerRadius: cornerRadius
        ))
    }
}
