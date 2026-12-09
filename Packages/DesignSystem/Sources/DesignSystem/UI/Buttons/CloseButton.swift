import Localization
import SwiftUI

extension View {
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
    public enum Style: Sendable {
        case glass
        case sheet
        case dialog
        case inspector
        case onPicture
    }

    private let style: Style
    private let action: () -> Void
    private let accessibilityLabel: String

    public init(
        style: Style = .glass,
        accessibilityLabel: String = L10n.Common.close,
        action: @escaping () -> Void
    ) {
        self.style = style
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        switch style {
        case .glass:
            Button(action: action) {
                glyph(Color.primaryDS)
                    .padding(.space8)
                    .dsGlass(isInteractive: true, in: Circle())
                    .dsMinimumHitTarget()
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(accessibilityLabel)
        case .sheet:
            Button(action: action) {
                glyph(Color.primaryDS)
                    .padding(.space8)
                    .background(Circle().fill(Color.backgroundSecondary))
                    .dsMinimumHitTarget()
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(accessibilityLabel)
        case .dialog:
            Button(action: action) {
                glyph(Color.regularChromeSecondary)
                    .frame(width: .size32, height: .size32)
                    .background(Circle().fill(Color.regularChromeButton))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(accessibilityLabel)
        case .inspector:
            Button(action: action) {
                glyph(Color.secondaryDS)
                    .regularSquare(InspectorMetrics.closeSize)
                    .background(Circle().fill(Color.regularRow))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabelWithTooltip(accessibilityLabel)
        case .onPicture:
            Button(action: action) {
                glyph(Color.white)
                    .regularSquare(InspectorMetrics.closeSize)
                    .background(Circle().fill(Color.black.opacity(InspectorMetrics.pictureScrimOpacity)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabelWithTooltip(accessibilityLabel)
        }
    }

    private func glyph(_ color: Color) -> some View {
        IconKit.close
            .resizable()
            .scaledToFit()
            .foregroundStyle(color)
            .frame(width: .iconXSmall, height: .iconXSmall)
    }
}

#Preview {
    ZStack {
        Color.black
        DSCloseButton(action: {})
    }
}

#Preview("Styles") {
    HStack(spacing: .space16) {
        DSCloseButton(style: .sheet) {}
        DSCloseButton(style: .dialog) {}
        DSCloseButton(style: .inspector) {}
        DSCloseButton(style: .onPicture) {}
            .background(Color.gray)
    }
    .padding(.space24)
}
