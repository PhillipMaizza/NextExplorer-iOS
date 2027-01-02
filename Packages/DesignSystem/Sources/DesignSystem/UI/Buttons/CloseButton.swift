import Localization
import SwiftUI

public extension View {
    /// Grows a small control's tappable area to the 44pt touch minimum without changing its layout
    /// size or how it draws: the hit region is padded out and the layout padding taken back. The Mac
    /// pointer has no such minimum, so it is a no op there.
    func dsMinimumHitTarget() -> some View {
        #if os(macOS)
            self
        #else
            modifier(DSMinimumHitTargetModifier())
        #endif
    }
}

#if os(iOS)
    private struct DSMinimumHitTargetModifier: ViewModifier {
        @State private var controlSize: CGSize = .zero

        func body(content: Content) -> some View {
            let expansion = DSHitTarget.expansion(for: controlSize)
            content
                .onGeometryChange(for: CGSize.self, of: \.size) { controlSize = $0 }
                .padding(.horizontal, expansion.width)
                .padding(.vertical, expansion.height)
                .contentShape(Rectangle())
                .padding(.horizontal, -expansion.width)
                .padding(.vertical, -expansion.height)
                .preference(key: DSHitTargetAppliedKey.self, value: true)
        }
    }

    /// Reports that a control went through `dsMinimumHitTarget`, so a test can tell a control that
    /// has the hit target from one that lost it (the modifier is otherwise invisible).
    struct DSHitTargetAppliedKey: PreferenceKey {
        static let defaultValue = false

        static func reduce(value: inout Bool, nextValue: () -> Bool) {
            value = value || nextValue()
        }
    }
#endif

enum DSHitTarget {
    static let minimumSize: CGFloat = .size44
    /// The hit region grows evenly on the two opposite sides of an axis.
    private static let sidesPerAxis: CGFloat = 2

    /// How far the hit region must reach past each side of a control of `size` for it to be at least
    /// `minimumSize` wide and tall. Zero for a side that is already large enough.
    static func expansion(for size: CGSize) -> CGSize {
        CGSize(
            width: max(0, (minimumSize - size.width) / sidesPerAxis),
            height: max(0, (minimumSize - size.height) / sidesPerAxis)
        )
    }
}

public struct DSCloseButton: View {
    public enum Size: Sendable {
        case regular
        case small

        var glyphWeight: Font.Weight {
            switch self {
            case .small: .bold
            case .regular: .regular
            }
        }

        var side: CGFloat {
            switch self {
            case .regular: .size32
            case .small: .size24
            }
        }

        var glyph: CGFloat {
            switch self {
            case .regular: .size12
            case .small: Constants.smallGlyph
            }
        }
    }

    private enum Constants {
        static let smallGlyph: CGFloat = 9
    }

    private let icon: Image
    private let size: Size
    private let accessibilityLabel: String
    private let action: () -> Void

    public init(
        icon: Image = IconKit.close,
        size: Size = .regular,
        accessibilityLabel: String = L10n.Common.close,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.size = size
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            icon
                .resizable()
                .scaledToFit()
                .fontWeight(size.glyphWeight)
                .regularSquare(size.glyph)
                .foregroundStyle(Color.secondaryDS)
                .regularSquare(size.side)
                .background(Circle().fill(Color.buttonFill))
                .contentShape(Circle())
                .dsMinimumHitTarget()
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityLabelWithTooltip(accessibilityLabel)
    }
}

#Preview("Sizes") {
    HStack(spacing: .space16) {
        DSCloseButton {}
        DSCloseButton(size: .small) {}
        DSCloseButton(icon: IconKit.back) {}
    }
    .padding(.space24)
}
