import Localization
import SwiftUI

extension EnvironmentValues {
    @Entry var isOnRaisedSurface = false
}

private enum Constants {
    static let hoverBorderOpacity: Double = 0.2
}

extension DSButtonSize {
    var regularHeight: ControlHeight {
        #if os(iOS)
            switch self {
            case .large: .xxLarge
            case .medium: .xLarge
            case .small: .medium
            }
        #else
            switch self {
            case .large: .regular
            case .medium: .small
            case .small: .mini
            }
        #endif
    }

    var regularPadding: CGFloat {
        #if os(iOS)
            switch self {
            case .large: CGFloat.space24
            case .medium: 20
            case .small: CGFloat.space16
            }
        #else
            switch self {
            case .large: CGFloat.space16
            case .medium: CGFloat.space12
            case .small: CGFloat.space8
            }
        #endif
    }

    var regularTextType: Typography.TextType {
        self == .small ? .label4 : .label3
    }
}

public enum ButtonTone: CaseIterable, Sendable {
    case neutral
    case success
    case accent

    var outlineColor: Color? {
        switch self {
        case .neutral: nil
        case .success: .positiveText
        case .accent: .accentText
        }
    }
}

extension DSButtonStyle {
    var regularFill: Color {
        #if os(iOS)
            backgroundColor
        #else
            self == .secondary ? .regularButtonRaised : backgroundColor
        #endif
    }

    func regularForeground(isDestructive: Bool, tone: ButtonTone) -> Color {
        switch self {
        case .primary: .onAccent
        case .success, .failure, .inverted: .white
        case .outline: Self.destructive(isDestructive, else: tone.outlineColor ?? .regularChromeText)
        case .secondary, .ghost: Self.destructive(isDestructive, else: .regularChromeText)
        case .tertiary: Self.destructive(isDestructive, else: .accentText)
        case .accentOutline: .accentText
        case .destructiveOutline, .destructiveText: .negativeText
        }
    }

    func regularBorder(isDestructive: Bool, tone: ButtonTone, isOnRaisedSurface: Bool = false) -> Color {
        if self == .destructiveOutline || self == .accentOutline {
            return borderColor
        }
        #if os(iOS)
            guard self == .outline || self == .secondary else { return .clear }
        #else
            guard self == .outline else { return .clear }
        #endif
        return Self.destructive(isDestructive, else: tone.outlineColor ?? (isOnRaisedSurface
                ? .regularRaisedLine
                : .regularLine))
    }

    private static func destructive(_ isDestructive: Bool, else color: Color) -> Color {
        isDestructive ? .negativeText : color
    }
}

public struct RegularButtonStyle: ButtonStyle {
    let style: DSButtonStyle
    let size: DSButtonSize
    let tone: ButtonTone

    init(style: DSButtonStyle, size: DSButtonSize, tone: ButtonTone = .neutral) {
        self.style = style
        self.size = size
        self.tone = tone
    }

    public func makeBody(configuration: Configuration) -> some View {
        RegularButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            isDestructive: configuration.role == .destructive,
            style: style,
            size: size,
            tone: tone
        )
    }
}

public extension ButtonStyle where Self == RegularButtonStyle {
    static func regularDS(
        _ style: DSButtonStyle = .secondary,
        size: DSButtonSize = .medium,
        tone: ButtonTone = .neutral
    ) -> RegularButtonStyle {
        RegularButtonStyle(style: style, size: size, tone: tone)
    }
}

private struct RegularButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let isDestructive: Bool
    let style: DSButtonStyle
    let size: DSButtonSize
    let tone: ButtonTone
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isOnRaisedSurface) private var isOnRaisedSurface

    var body: some View {
        label
            .type(size.regularTextType)
            .lineLimit(1)
            .foregroundStyle(style.regularForeground(isDestructive: isDestructive, tone: tone))
            .padding(.horizontal, size.regularPadding)
            .regularMinHeight(size.regularHeight)
            .background {
                #if os(macOS)
                    if style == .secondary, colorScheme == .dark {
                        ButtonShape.pill.fill(style.regularFill)
                            .elevation(.level1)
                    } else {
                        ButtonShape.pill.fill(style.regularFill)
                    }
                #else
                    ButtonShape.pill.fill(style.regularFill)
                #endif
            }
            .overlay(
                ButtonShape.pill.strokeBorder(
                    style.regularBorder(isDestructive: isDestructive, tone: tone, isOnRaisedSurface: isOnRaisedSurface),
                    lineWidth: .borderWidthHairline
                )
            )
            .modifier(ButtonInteraction(
                shape: ButtonShape.pill,
                isPressed: isPressed,
                bordersOnHover: style == .secondary
            ))
    }
}

public struct ToolbarButtonStyle: ButtonStyle {
    let isAccent: Bool

    init(isAccent: Bool = false) {
        self.isAccent = isAccent
    }

    public func makeBody(configuration: Configuration) -> some View {
        ToolbarButtonBody(label: configuration.label, isPressed: configuration.isPressed, isAccent: isAccent)
    }
}

public extension ButtonStyle where Self == ToolbarButtonStyle {
    static var regularToolbar: ToolbarButtonStyle {
        ToolbarButtonStyle()
    }

    static var regularToolbarAccent: ToolbarButtonStyle {
        ToolbarButtonStyle(isAccent: true)
    }
}

private struct ToolbarButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let isAccent: Bool

    var body: some View {
        label
            .labelStyle(.iconOnly)
            .type(.body2(.regular))
            .regularSquare(.iconSmall)
            .foregroundStyle(isAccent ? Color.onAccent : Color.regularChromeText)
            .regularSquare(ControlHeight.large.points)
            .background(Circle().fill(isAccent ? Color.accent : Color.regularChromeButton))
            .modifier(ButtonInteraction(shape: Circle(), isPressed: isPressed))
    }
}

enum ButtonShape {
    static let pill = Capsule(style: .circular)
}

struct ButtonInteraction<S: InsettableShape>: ViewModifier {
    let shape: S
    let isPressed: Bool
    var bordersOnHover = false
    var scalesOnPress = true
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .overlay(shape.fill(Color.regularChromeText.opacity(tintOpacity)))
            .overlay(
                shape.strokeBorder(
                    Color.regularChromeText
                        .opacity(bordersOnHover && tintOpacity > 0 ? Constants.hoverBorderOpacity : 0),
                    lineWidth: .borderWidthHairline
                )
            )
            .regularFocusRing(isFocused, in: shape)
            .contentShape(shape)
            .regularDisabledDim()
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
                Button(L10n.Common.save) {}.buttonStyle(.regularDS(.primary, size: size))
                Button(L10n.Common.cancel) {}.buttonStyle(.regularDS(.secondary, size: size))
                Button(L10n.Common.delete, role: .destructive) {}.buttonStyle(.regularDS(.secondary, size: size))
                Button(L10n.Common.remove) {}.buttonStyle(.regularDS(.failure, size: size))
                Button(L10n.Common.edit) {}.buttonStyle(.regularDS(.outline, size: size))
                Button(L10n.Common.share) {}.buttonStyle(.regularDS(.tertiary, size: size))
            }
        }
        HStack(spacing: .space8) {
            ForEach(ButtonTone.allCases, id: \.self) { tone in
                Button(L10n.Common.edit) {}.buttonStyle(.regularDS(.outline, size: .small, tone: tone))
            }
            Button(L10n.Common.delete, role: .destructive) {}.buttonStyle(.regularDS(.outline, size: .small))
        }
        HStack(spacing: .space8) {
            Button(L10n.Common.save) {}.buttonStyle(.regularDS(.primary)).disabled(true)
            Button(L10n.Common.cancel) {}.buttonStyle(.regularDS(.secondary)).disabled(true)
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
