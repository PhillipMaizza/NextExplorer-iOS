import SwiftUI

public enum DSButtonStyle: CaseIterable, Hashable, Sendable {
    /// Filled accent background: primary call to action.
    case primary
    /// Light neutral fill, neutral text: the action beside a filled one.
    case secondary
    /// Transparent background, accent text: low emphasis inline action.
    case tertiary
    /// Transparent, no border, no lift, neutral text: a dismiss ("Cancel") that shouldn't
    /// compete with the primary CTA beside it. Unlike `.tertiary` the label isn't accent.
    case ghost
    /// Filled positive background: confirms a completed action.
    case success
    /// Filled negative background: flags a failed action.
    case failure

    func backgroundColor(isEnabled: Bool = true) -> Color {
        switch self {
        case .primary: isEnabled ? .accent : .unavailableFill
        case .secondary: .buttonFill
        case .tertiary, .ghost: .clear
        case .success: isEnabled ? .positiveFill : .positive.opacity(.opacityTint)
        case .failure: isEnabled ? .negativeFill : .negative.opacity(.opacityTint)
        }
    }

    func labelColor(isEnabled: Bool = true, isDestructive: Bool = false, tone: ButtonTone = .neutral) -> Color {
        switch self {
        case .primary: isEnabled ? .onAccent : .unavailableText
        case .success, .failure: isEnabled ? .white : .tertiaryText
        case .secondary, .ghost, .tertiary:
            isEnabled ? quietLabelColor(isDestructive: isDestructive, tone: tone) : .tertiaryText
        }
    }

    private func quietLabelColor(isDestructive: Bool, tone: ButtonTone) -> Color {
        guard !isDestructive else { return .negativeText }
        return switch self {
        case .tertiary: .accentText
        case .secondary: tone.labelColor
        default: .regularChromeText
        }
    }
}

public enum ButtonTone: CaseIterable, Sendable {
    case neutral
    case accent

    var labelColor: Color {
        switch self {
        case .neutral: .regularChromeText
        case .accent: .accentText
        }
    }
}

public enum DSButtonSize: CaseIterable, Hashable, Sendable {
    case large
    case medium
    case small

    var touchHeight: ControlHeight {
        switch self {
        case .large: .xxLarge
        case .medium: .xLarge
        case .small: .medium
        }
    }

    var pointerHeight: ControlHeight {
        switch self {
        case .large: .regular
        case .medium: .small
        case .small: .mini
        }
    }

    var touchPadding: CGFloat {
        switch self {
        case .large: .space24
        case .medium: 20
        case .small: .space16
        }
    }

    var pointerPadding: CGFloat {
        switch self {
        case .large: .space16
        case .medium: .space12
        case .small: .space8
        }
    }

    var textType: Typography.TextType {
        switch self {
        case .small: .body3(.semibold)
        case .large, .medium: .body2(.semibold)
        }
    }
}

public enum DSButtonWidth: Sendable {
    case fitting
    case full

    func height(for size: DSButtonSize) -> ControlHeight {
        #if os(iOS)
            size.touchHeight
        #else
            switch self {
            case .full: size.touchHeight
            case .fitting: size.pointerHeight
            }
        #endif
    }

    func horizontalPadding(for size: DSButtonSize) -> CGFloat {
        guard self == .fitting else { return .space16 }
        #if os(iOS)
            return size.touchPadding
        #else
            return size.pointerPadding
        #endif
    }

    var maximum: CGFloat? {
        switch self {
        case .full: .infinity
        case .fitting: nil
        }
    }
}

private enum Constants {
    static let loadingOpacity: Double = 0.7
    static let lineLimit = 2
    #if os(iOS)
        static let verticalPadding: CGFloat = .space8
    #else
        static let verticalPadding: CGFloat = .space4
    #endif
}

/// A plain tappable row, icon or button that shrinks a little while pressed, without any of
/// `.plain`'s visual side effects.
public struct DSPressableButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.pressScale(configuration.isPressed).regularDisabledDim()
    }
}

private struct AnimatedLabelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.pressScale(configuration.isPressed)
    }
}

public struct DSFilledButtonStyle: ButtonStyle {
    let style: DSButtonStyle
    let size: DSButtonSize
    let width: DSButtonWidth
    let tone: ButtonTone
    let isLoading: Bool

    public func makeBody(configuration: Configuration) -> some View {
        FilledButtonBody(
            label: configuration.label.glowsWhenRedacted(),
            isPressed: configuration.isPressed,
            isDestructive: configuration.role == .destructive,
            chrome: self
        )
    }
}

public extension ButtonStyle where Self == DSFilledButtonStyle {
    static func ds(
        _ style: DSButtonStyle = .secondary,
        size: DSButtonSize = .medium,
        width: DSButtonWidth = .fitting,
        tone: ButtonTone = .neutral,
        isLoading: Bool = false
    ) -> DSFilledButtonStyle {
        DSFilledButtonStyle(style: style, size: size, width: width, tone: tone, isLoading: isLoading)
    }
}

private struct FilledButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let isDestructive: Bool
    let chrome: DSFilledButtonStyle
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isDrawnEnabled: Bool {
        isEnabled || chrome.isLoading
    }

    private var labelColor: Color {
        chrome.style.labelColor(isEnabled: isDrawnEnabled, isDestructive: isDestructive, tone: chrome.tone)
    }

    var body: some View {
        label
            .type(chrome.size.textType)
            .multilineTextAlignment(.center)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : Constants.lineLimit)
            .opacity(chrome.isLoading ? 0 : 1)
            .overlay {
                if chrome.isLoading {
                    DSSpinner(size: .small, color: chrome.style == .ghost ? .accent : labelColor)
                }
            }
            .foregroundStyle(labelColor)
            .padding(.horizontal, chrome.width.horizontalPadding(for: chrome.size))
            .padding(.vertical, Constants.verticalPadding)
            .frame(maxWidth: chrome.width.maximum)
            .fixedSize(horizontal: false, vertical: true)
            .regularMinHeight(chrome.width.height(for: chrome.size))
            .background(ButtonShape.pill.fill(chrome.style.backgroundColor(isEnabled: isDrawnEnabled)))
            .modifier(ButtonInteraction(
                shape: ButtonShape.pill,
                isPressed: isPressed,
                disabledOpacity: 1
            ))
            .opacity(chrome.isLoading ? Constants.loadingOpacity : 1)
            .dsMinimumHitTarget()
            .allowsHitTesting(!chrome.isLoading)
            .animation(DSMotion.quickFade, value: chrome.isLoading)
    }
}

public struct DSButtonLabel: View {
    private let title: String
    private let icon: Image

    public init(_ title: String, icon: Image) {
        self.title = title
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: .space8) {
            icon.iconFrame(.size16)
            Text(title)
        }
    }
}

public struct DSButtonPair<Main: View, Other: View>: View {
    private let main: Main
    private let other: Other

    public init(@ViewBuilder main: () -> Main, @ViewBuilder other: () -> Other) {
        self.main = main()
        self.other = other()
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: .space12) {
                other
                main
            }
            VStack(spacing: .space8) {
                main
                other
            }
        }
    }
}

/// A CTA button that morphs between a full width capsule and a circle `size` wide: for async
/// actions that show a spinner while in flight and a distinct end state (e.g. a checkmark or an X) in place, like "Test
/// Connection".
public struct DSAnimatedButton<Content: View, Phase: Equatable>: View {
    @Environment(\.isEnabled) private var isEnabled

    private let phase: Phase
    private let isCollapsed: Bool
    private let style: DSButtonStyle
    private let size: DSButtonSize
    private let action: () -> Void
    private let content: Content
    @ControlScale private var scale

    public init(
        phase: Phase,
        isCollapsed: Bool,
        style: DSButtonStyle = .primary,
        size: DSButtonSize = .medium,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.phase = phase
        self.isCollapsed = isCollapsed
        self.style = style
        self.size = size
        self.action = action
        self.content = content()
    }

    private var height: CGFloat {
        _scale.height(size.touchHeight.points)
    }

    public var body: some View {
        GeometryReader { proxy in
            Button(action: action) {
                content
                    .foregroundStyle(style.labelColor(isEnabled: isEnabled))
                    .multilineTextAlignment(.center)
                    .lineLimit(Constants.lineLimit)
                    .padding(.horizontal, isCollapsed ? .zero : .space16)
                    .animation(DSMotion.quickFade, value: phase)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Without this, only the pixels the label actually draws (the text glyphs)
                    // register taps: the rest of the expanded frame is transparent, so most of
                    // the pill was visually a button but not actually tappable.
                    .contentShape(Rectangle())
            }
            .buttonStyle(AnimatedLabelButtonStyle())
            .allowsHitTesting(!isCollapsed && isEnabled)
            .animation(DSMotion.quickFade, value: isEnabled)
            .modifier(
                MorphingButtonChrome(
                    progress: isCollapsed ? 1 : 0,
                    expandedWidth: proxy.size.width,
                    height: height,
                    fillColor: style.backgroundColor(isEnabled: isEnabled)
                )
            )
            .frame(maxWidth: .infinity)
            .animation(
                DSMotion.listDiff,
                value: isCollapsed
            )
        }
        .frame(height: height)
    }
}

/// Derives the capsule's width from one interpolated `progress` (0 = expanded, 1 = collapsed
/// circle `height` wide).
struct MorphingButtonChrome: Animatable, ViewModifier {
    var progress: CGFloat
    let expandedWidth: CGFloat
    let height: CGFloat
    let fillColor: Color

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    /// Pure width interpolation, split out from `body(content:)` so it's testable
    /// without rendering a `View`. `nonisolated` because `ViewModifier` conformance would
    /// otherwise infer these onto `MainActor`, even though the math touches no UI state.
    nonisolated static func width(progress: CGFloat, expandedWidth: CGFloat, height: CGFloat) -> CGFloat {
        expandedWidth + (height - expandedWidth) * progress
    }

    func body(content: Content) -> some View {
        let width = Self.width(progress: progress, expandedWidth: expandedWidth, height: height)
        content
            .frame(width: width, height: height)
            .background(Capsule().fill(fillColor))
    }
}

#Preview("Button styles") {
    VStack(spacing: .space12) {
        ForEach(DSButtonStyle.allCases, id: \.self) { style in
            Button(String(describing: style).capitalized) {}
                .buttonStyle(.ds(style, width: .full))
        }
        Button("Loading") {}
            .buttonStyle(.ds(.primary, width: .full, isLoading: true))
        Button("Unavailable") {}
            .buttonStyle(.ds(.primary, width: .full))
            .disabled(true)
        DSButtonPair {
            Button("Save") {}.buttonStyle(.ds(.primary, width: .full))
        } other: {
            Button("Cancel") {}.buttonStyle(.ds(.ghost, width: .full))
        }
    }
    .padding(.space24)
}
