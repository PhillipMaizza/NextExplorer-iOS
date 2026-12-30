import Localization
import SwiftUI

public struct ToolbarButtonStyle: ButtonStyle {
    let isAccent: Bool
    let height: ControlHeight

    init(isAccent: Bool = false, height: ControlHeight = .large) {
        self.isAccent = isAccent
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        ToolbarButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            isAccent: isAccent,
            height: height
        )
    }
}

public extension ButtonStyle where Self == ToolbarButtonStyle {
    static var regularToolbar: ToolbarButtonStyle {
        ToolbarButtonStyle()
    }

    static func regularToolbar(_ height: ControlHeight) -> ToolbarButtonStyle {
        ToolbarButtonStyle(height: height)
    }

    static var regularToolbarAccent: ToolbarButtonStyle {
        ToolbarButtonStyle(isAccent: true)
    }
}

private struct ToolbarButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let isAccent: Bool
    let height: ControlHeight

    var body: some View {
        label
            .labelStyle(.iconOnly)
            .type(.body2(.regular))
            .regularSquare(.size16)
            .foregroundStyle(isAccent ? Color.onAccent : Color.regularChromeText)
            .regularSquare(height.points)
            .background(Circle().fill(isAccent ? Color.accent : Color.regularChromeButton))
            .modifier(ButtonInteraction(shape: Circle(), isPressed: isPressed))
            .dynamicTypeSize(.large)
            .dsMinimumHitTarget()
    }
}

enum ButtonShape {
    static let pill = Capsule(style: .circular)
}

struct ButtonInteraction<S: InsettableShape>: ViewModifier {
    let shape: S
    let isPressed: Bool
    var scalesOnPress = true
    var disabledOpacity = Double.opacityDim
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .overlay(shape.fill(Color.regularChromeText.opacity(tintOpacity)))
            .regularFocusRing(isFocused, in: shape)
            .contentShape(shape)
            .opacity(isEnabled ? 1 : disabledOpacity)
            .animation(DSMotion.stateFade, value: isEnabled)
            .pressScale(isPressed && isEnabled && scalesOnPress)
            .onHover { isHovered = $0 }
            .animation(DSMotion.quickFade, value: isHovered)
            .animation(DSMotion.quickFade, value: isPressed)
    }

    private var tintOpacity: Double {
        guard isEnabled else { return 0 }
        if isPressed {
            return .opacityFaint
        }
        return isHovered ? .opacityHover : 0
    }
}

public extension View {
    func pressScale(_ isPressed: Bool) -> some View {
        modifier(PressScale(isPressed: isPressed))
    }
}

public extension View {
    func swapInPlace(_ value: some Hashable) -> some View {
        ZStack {
            id(value).transition(.scale(scale: DSMotion.swapScale).combined(with: .opacity))
        }
        .animation(DSMotion.quickFade, value: value)
    }
}

private struct PressScale: ViewModifier {
    let isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed && !reduceMotion ? DSMotion.pressedScale : 1)
            .animation(reduceMotion ? nil : DSMotion.press, value: isPressed)
    }
}

extension View {
    func regularFocusRing(_ isFocused: Bool, in shape: some InsettableShape) -> some View {
        focusEffectDisabled()
            .overlay(
                shape
                    .strokeBorder(Color.regularFocusRing, lineWidth: .borderWidthFocused)
                    .opacity(isFocused ? 1 : 0)
            )
    }
}

public extension View {
    func regularKeyFocus(_ isFocused: FocusState<Bool>.Binding) -> some View {
        background {
            Color.clear
                .focusable()
                .focused(isFocused)
                .focusEffectDisabled()
        }
    }

    func regularKeyFocus<Value: Hashable>(_ focus: FocusState<Value?>.Binding, equals value: Value) -> some View {
        background {
            Color.clear
                .focusable()
                .focused(focus, equals: value)
                .focusEffectDisabled()
        }
    }
}

#Preview("Buttons") {
    VStack(alignment: .leading, spacing: .space16) {
        ForEach(DSButtonSize.allCases, id: \.self) { size in
            HStack(spacing: .space8) {
                Button(L10n.Common.save) {}.buttonStyle(.ds(.primary, size: size))
                Button(L10n.Common.cancel) {}.buttonStyle(.ds(.secondary, size: size))
                Button(L10n.Common.delete, role: .destructive) {}.buttonStyle(.ds(.secondary, size: size))
                Button(L10n.Common.remove) {}.buttonStyle(.ds(.failure, size: size))
                Button(L10n.Common.edit) {}.buttonStyle(.ds(.secondary, size: size))
                Button(L10n.Common.share) {}.buttonStyle(.ds(.tertiary, size: size))
            }
        }
        HStack(spacing: .space8) {
            ForEach(ButtonTone.allCases, id: \.self) { tone in
                Button(L10n.Common.edit) {}.buttonStyle(.ds(.secondary, size: .small, tone: tone))
            }
            Button(L10n.Common.delete, role: .destructive) {}.buttonStyle(.ds(.secondary, size: .small))
        }
        HStack(spacing: .space8) {
            Button(L10n.Common.save) {}.buttonStyle(.ds(.primary)).disabled(true)
            Button(L10n.Common.cancel) {}.buttonStyle(.ds(.secondary)).disabled(true)
        }
    }
    .padding(.space24)
    .background(Color.regularRow)
}

#Preview("Toolbar buttons") {
    HStack(spacing: .space12) {
        Button {} label: { Label { Text(L10n.Common.more) } icon: { IconKit.moreOptions } }.buttonStyle(.regularToolbar)
        Button {} label: {
            Label { Text(L10n.Common.share) } icon: { IconKit.link.iconFrame(ActionMenuMetrics.iconSize) }
        }
        .buttonStyle(.regularToolbar)
        Button {} label: {
            Label { Text(L10n.Common.download) } icon: { IconKit.upload.iconFrame(ActionMenuMetrics.iconSize) }
        }
        .buttonStyle(.regularToolbarAccent)
        Button {} label: { Label { Text(L10n.Common.more) } icon: { IconKit.moreOptions } }.buttonStyle(.regularToolbar)
            .disabled(true)
    }
    .padding(.space24)
    .background(Color.regularChrome)
}
