import Localization
import SwiftUI

public struct DSIconButton: View {
    private enum Metrics {
        static let miniGlyph: CGFloat = 9
        static let tinySide: CGFloat = .size20
        static let tinyGlyph: CGFloat = .space8
    }

    public enum Size {
        case regular
        case compact
        case mini
        case tiny

        var side: CGFloat {
            switch self {
            case .regular: ControlHeight.large.points
            case .compact: ControlHeight.regular.points
            case .mini: ControlHeight.mini.points
            case .tiny: Metrics.tinySide
            }
        }

        var glyph: CGFloat {
            switch self {
            case .regular: .iconSmall
            case .compact: .iconXSmall
            case .mini: Metrics.miniGlyph
            case .tiny: Metrics.tinyGlyph
            }
        }

        var weight: Font.Weight {
            self == .mini || self == .tiny ? .bold : .regular
        }
    }

    let icon: Image
    let label: String
    let isFilled: Bool
    let size: Size
    let tint: Color
    let action: () -> Void

    public init(
        _ icon: Image,
        label: String,
        isFilled: Bool = true,
        size: Size = .regular,
        tint: Color = .primaryDS,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.label = label
        self.isFilled = isFilled
        self.size = size
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            IconGlyph(icon, isFilled: isFilled, size: size, tint: tint)
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityLabelWithTooltip(label)
    }
}

public struct IconGlyph: View {
    let icon: Image
    let isFilled: Bool
    let size: DSIconButton.Size
    let tint: Color
    @Environment(\.isEnabled) private var isEnabled

    public init(
        _ icon: Image,
        isFilled: Bool = true,
        size: DSIconButton.Size = .regular,
        tint: Color = .primaryDS
    ) {
        self.icon = icon
        self.isFilled = isFilled
        self.size = size
        self.tint = tint
    }

    public var body: some View {
        icon
            .resizable()
            .scaledToFit()
            .fontWeight(size.weight)
            .regularSquare(size.glyph)
            .foregroundStyle(isEnabled ? tint : Color.regularChromeDisabled)
            .regularSquare(size.side)
            .background {
                if isFilled {
                    Circle().fill(Color.regularButtonRaised)
                        .elevation(.level1)
                }
            }
            .contentShape(Circle())
    }
}

#Preview("Icon buttons") {
    HStack(spacing: .space8) {
        DSIconButton(IconKit.ellipsis, label: L10n.Common.more) {}
        DSIconButton(IconKit.close, label: L10n.Common.close, isFilled: false) {}
        DSIconButton(IconKit.close, label: L10n.Common.close, size: .compact) {}
        DSIconButton(IconKit.retry, label: L10n.Common.retry, size: .mini, tint: .accentText) {}
        DSIconButton(IconKit.close, label: L10n.Common.close, size: .mini, tint: .secondaryDS) {}
        DSIconButton(IconKit.close, label: L10n.Common.remove, size: .tiny, tint: .secondaryDS) {}
    }
    .padding(.space16)
    .background(Color.regularCard)
}
