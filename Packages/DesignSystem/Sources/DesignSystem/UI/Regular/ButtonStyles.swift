import Localization
import SwiftUI

private enum Constants {
    static let hoverOpacity: Double = 0.06
    static let hoverBorderOpacity: Double = 0.2
    static let pressedOpacity: Double = .opacityFaint
}

extension DSButtonSize {
    var macHeight: ControlHeight {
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

    var macPadding: CGFloat {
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

    var macTextType: Typography.TextType {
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
    var macFill: Color {
        #if os(iOS)
            backgroundColor
        #else
            self == .secondary ? .macButtonRaised : backgroundColor
        #endif
    }

    func macForeground(isDestructive: Bool, tone: ButtonTone) -> Color {
        switch self {
        case .primary: .onAccent
        case .success, .failure, .inverted: .white
        case .outline: Self.destructive(isDestructive, else: tone.outlineColor ?? .macChromeText)
        case .secondary, .ghost: Self.destructive(isDestructive, else: .macChromeText)
        case .tertiary: Self.destructive(isDestructive, else: .accentText)
        case .destructiveOutline, .destructiveText: .negativeText
        }
    }

    func macBorder(isDestructive: Bool, tone: ButtonTone) -> Color {
        if self == .destructiveOutline {
            return borderColor
        }
        #if os(iOS)
            guard self == .outline || self == .secondary else { return .clear }
        #else
            guard self == .outline else { return .clear }
        #endif
        return Self.destructive(isDestructive, else: tone.outlineColor ?? .macLine)
    }

    private static func destructive(_ isDestructive: Bool, else color: Color) -> Color {
        isDestructive ? .negativeText : color
    }
}

public struct RegularButtonStyle: ButtonStyle {
    let style: DSButtonStyle
    let size: DSButtonSize
    let tone: ButtonTone

    public init(style: DSButtonStyle, size: DSButtonSize, tone: ButtonTone = .neutral) {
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
    static func macDS(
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

    var body: some View {
        label
            .type(size.macTextType)
            .lineLimit(1)
            .foregroundStyle(style.macForeground(isDestructive: isDestructive, tone: tone))
            .padding(.horizontal, size.macPadding)
            .macMinHeight(size.macHeight)
            .background {
                #if os(macOS)
                    if style == .secondary, colorScheme == .dark {
                        ButtonShape.pill.fill(style.macFill)
                            .elevation(.level1)
                    } else {
                        ButtonShape.pill.fill(style.macFill)
                    }
                #else
                    ButtonShape.pill.fill(style.macFill)
                #endif
            }
            .overlay(
                ButtonShape.pill.strokeBorder(
                    style.macBorder(isDestructive: isDestructive, tone: tone),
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

    public init(isAccent: Bool = false) {
        self.isAccent = isAccent
    }

    public func makeBody(configuration: Configuration) -> some View {
        ToolbarButtonBody(label: configuration.label, isPressed: configuration.isPressed, isAccent: isAccent)
    }
}

public extension ButtonStyle where Self == ToolbarButtonStyle {
    static var macToolbar: ToolbarButtonStyle {
        ToolbarButtonStyle()
    }

    static var macToolbarAccent: ToolbarButtonStyle {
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
            .macSquare(.iconSmall)
            .foregroundStyle(isAccent ? Color.onAccent : Color.macChromeText)
            .macSquare(ControlHeight.large.points)
            .background(Circle().fill(isAccent ? Color.accent : Color.macChromeButton))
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
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isFocused) private var isFocused
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .overlay(shape.fill(Color.macChromeText.opacity(tintOpacity)))
            .overlay(
                shape.strokeBorder(
                    Color.macChromeText.opacity(bordersOnHover && tintOpacity > 0 ? Constants.hoverBorderOpacity : 0),
                    lineWidth: .borderWidthHairline
                )
            )
            .macFocusRing(isFocused, in: shape)
            .contentShape(shape)
            .macDisabledDim()
            .onHover { isHovered = $0 }
            .animation(DSMotion.quickFade, value: isHovered)
            .animation(DSMotion.quickFade, value: isPressed)
    }

    private var tintOpacity: Double {
        guard isEnabled else { return 0 }
        if isPressed {
            return Constants.pressedOpacity
        }
        return isHovered ? Constants.hoverOpacity : 0
    }
}

extension View {
    func macFocusRing(_ isFocused: Bool, in shape: some InsettableShape) -> some View {
        focusEffectDisabled()
            .overlay(
                shape
                    .strokeBorder(Color.macFocusRing, lineWidth: .borderWidthFocused)
                    .opacity(isFocused ? 1 : 0)
            )
    }
}

public extension View {
    func macKeyFocus(_ isFocused: FocusState<Bool>.Binding) -> some View {
        background {
            Color.clear
                .focusable()
                .focused(isFocused)
                .focusEffectDisabled()
        }
    }

    func macKeyFocus<Value: Hashable>(_ focus: FocusState<Value?>.Binding, equals value: Value) -> some View {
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
                Button(L10n.Common.save) {}.buttonStyle(.macDS(.primary, size: size))
                Button(L10n.Common.cancel) {}.buttonStyle(.macDS(.secondary, size: size))
                Button(L10n.Common.delete, role: .destructive) {}.buttonStyle(.macDS(.secondary, size: size))
                Button(L10n.Common.remove) {}.buttonStyle(.macDS(.failure, size: size))
                Button(L10n.Common.edit) {}.buttonStyle(.macDS(.outline, size: size))
                Button(L10n.Common.share) {}.buttonStyle(.macDS(.tertiary, size: size))
            }
        }
        HStack(spacing: .space8) {
            ForEach(ButtonTone.allCases, id: \.self) { tone in
                Button(L10n.Common.edit) {}.buttonStyle(.macDS(.outline, size: .small, tone: tone))
            }
            Button(L10n.Common.delete, role: .destructive) {}.buttonStyle(.macDS(.outline, size: .small))
        }
        HStack(spacing: .space8) {
            Button(L10n.Common.save) {}.buttonStyle(.macDS(.primary)).disabled(true)
            Button(L10n.Common.cancel) {}.buttonStyle(.macDS(.secondary)).disabled(true)
        }
    }
    .padding(.space24)
    .background(Color.macRow)
}

#Preview("Toolbar buttons") {
    HStack(spacing: .space12) {
        Button {} label: { Label { Text(L10n.Common.more) } icon: { IconKit.moreOptions } }.buttonStyle(.macToolbar)
        Button {} label: {
            Label { Text(L10n.Common.share) } icon: { IconKit.link.iconFrame(ActionMenuMetrics.iconSize) }
        }
        .buttonStyle(.macToolbar)
        Button {} label: {
            Label { Text(L10n.Common.download) } icon: { IconKit.upload.iconFrame(ActionMenuMetrics.iconSize) }
        }
        .buttonStyle(.macToolbarAccent)
        Button {} label: { Label { Text(L10n.Common.more) } icon: { IconKit.moreOptions } }.buttonStyle(.macToolbar)
            .disabled(true)
    }
    .padding(.space24)
    .background(Color.macChrome)
}
