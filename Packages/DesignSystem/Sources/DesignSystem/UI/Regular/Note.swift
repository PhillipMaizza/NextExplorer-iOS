import Localization
import SwiftUI

public extension EnvironmentValues {
    @Entry var regularInsetFill = Color.regularRow
}

public extension View {
    func regularSheetSurface() -> some View {
        #if os(iOS)
            presentationBackground(Color.backgroundPrimary)
                .environment(\.regularInsetFill, Color.backgroundSecondary)
        #else
            presentationBackground(Color.regularCard)
        #endif
    }
}

private extension VerticalAlignment {
    enum NoteIcon: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    static let noteIcon = VerticalAlignment(NoteIcon.self)
}

private extension ViewDimensions {
    func iconCenter(isOnFirstLine: Bool) -> CGFloat {
        let baselines = self[.lastTextBaseline] - self[.firstTextBaseline]
        let lineHeight = height - baselines
        let isTall = baselines > lineHeight * DSGlyphAlignment.centredLineGaps
        return isOnFirstLine || isTall
            ? self[.firstTextBaseline] - DSGlyphAlignment.baselineDrop
            : self[VerticalAlignment.center]
    }
}

enum DSGlyphAlignment {
    static let centredLineGaps: CGFloat = 1.5
    static let baselineDrop: CGFloat = 5
}

public struct DSNote: View {
    public enum Kind: Sendable {
        case error
        case warning
        case info
        case success
    }

    public enum Surface: Sendable {
        case tinted
        case plain
        case text

        var padding: CGFloat {
            switch self {
            case .tinted: .space12
            case .plain, .text: .zero
            }
        }

        var iconSize: CGFloat {
            switch self {
            case .plain: .size12
            case .tinted, .text: .size14
            }
        }

        func fill(for kind: Kind) -> Color {
            switch self {
            case .tinted: kind.fill
            case .plain, .text: .clear
            }
        }
    }

    public enum ActionStyle: Sendable {
        case button
        case link
    }

    public enum Alignment: Sendable {
        case leading
        case center

        var maxWidth: CGFloat? {
            switch self {
            case .leading: nil
            case .center: Constants.centeredMaxWidth
            }
        }

        var frame: SwiftUI.Alignment {
            switch self {
            case .leading: .leading
            case .center: .center
            }
        }

        var text: TextAlignment {
            switch self {
            case .leading: .leading
            case .center: .center
            }
        }
    }

    private enum Constants {
        static let centeredMaxWidth: CGFloat = 360
    }

    private let text: String
    private let kind: Kind
    private let surface: Surface
    private let alignment: Alignment
    private let title: String?
    private let icon: Image?
    private let messageStyle: Typography.TextStyle?
    private let actionStyle: ActionStyle
    @Environment(\.screen) private var screen
    private let action: (title: String, run: () -> Void)?

    public init(
        _ text: String,
        kind: Kind,
        surface: Surface = .tinted,
        alignment: Alignment = .leading,
        title: String? = nil,
        icon: Image? = nil,
        messageStyle: Typography.TextStyle? = nil,
        actionTitle: String? = nil,
        actionStyle: ActionStyle = .button,
        action: @escaping () -> Void = {}
    ) {
        self.actionStyle = actionStyle
        self.text = text
        self.kind = kind
        self.surface = surface
        self.alignment = alignment
        self.title = title
        self.messageStyle = messageStyle
        self.icon = icon
        self.action = actionTitle.map { ($0, action) }
    }

    private var isActionStacked: Bool {
        action != nil && screen == .phone
    }

    private enum ActionPlacement {
        case trailing
        case below
    }

    public var body: some View {
        Group {
            if action == nil || screen == .phone {
                content(placement: .below)
            } else {
                ViewThatFits(in: .horizontal) {
                    content(placement: .trailing)
                    content(placement: .below)
                }
            }
        }
        .frame(maxWidth: alignment.maxWidth)
        .padding(surface.padding)
        .background(
            RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                .fill(surface.fill(for: kind))
        )
        .accessibilityElement(children: action == nil ? .combine : .contain)
        .announcesError(kind == .error ? [title, text].compactMap(\.self).joined(separator: ". ") : nil)
    }

    private func content(placement: ActionPlacement) -> some View {
        HStack(spacing: .space8) {
            message(placement: placement)
            if let action, placement == .trailing {
                Spacer(minLength: .space8)
                actionButton(action).fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment.frame)
    }

    private func message(placement: ActionPlacement) -> some View {
        let isOnFirstLine = title != nil || isActionStacked
        return HStack(alignment: .noteIcon, spacing: .space8) {
            if alignment == .leading, surface != .text {
                (icon ?? kind.icon)
                    .iconFrame(surface.iconSize)
                    .foregroundStyle(kind.tint)
                    .alignmentGuide(.noteIcon) { $0[VerticalAlignment.center] }
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: .space4) {
                if let title {
                    Text(title)
                        .type(.body2(.semibold))
                        .multilineTextAlignment(alignment.text)
                }
                Text(text)
                    .type(.body3(.regular), style: messageStyle ?? textStyle)
                    .multilineTextAlignment(alignment.text)
                    .fixedSize(horizontal: placement == .trailing, vertical: true)
                if let action, placement == .below {
                    actionButton(action).fixedSize()
                        .padding(.top, screen.usesPadDesign ? .space12 : .space4)
                }
            }
            .frame(maxWidth: placement == .trailing || alignment == .center ? nil : .infinity, alignment: .leading)
            .alignmentGuide(.noteIcon) { $0.iconCenter(isOnFirstLine: isOnFirstLine) }
        }
    }

    private var textStyle: Typography.TextStyle {
        switch surface {
        case .text: .custom(kind.textTint)
        case .tinted, .plain: title == nil ? .primaryOnSurface : .secondary
        }
    }

    @ViewBuilder
    private func actionButton(_ action: (title: String, run: () -> Void)) -> some View {
        switch screen == .phone ? .link : actionStyle {
        case .button:
            Button(action.title, action: action.run)
                .buttonStyle(.ds(.secondary, size: .small))
        case .link:
            Button(action: action.run) {
                Text(action.title).type(.body3(.semibold), style: .link)
            }
            .buttonStyle(DSPressableButtonStyle())
            .dsMinimumHitTarget()
        }
    }
}

extension DSNote.Kind {
    var icon: Image {
        switch self {
        case .error: IconKit.errorFill
        case .warning: IconKit.warning
        case .info: IconKit.infoFill
        case .success: IconKit.checkmarkCircleFill
        }
    }

    var fill: Color {
        switch self {
        case .warning: .accent.opacity(.opacityWash)
        case .error: .negative.opacity(.opacityTint)
        case .info, .success: tint.opacity(.opacityTint)
        }
    }

    var textTint: Color {
        switch self {
        case .error: .negativeText
        case .warning, .info: tint
        case .success: .positiveText
        }
    }

    var tint: Color {
        switch self {
        case .error: .negativeText
        case .warning: .accentText
        case .info: .regularTagBlue
        case .success: .positive
        }
    }
}

#Preview("Notes") {
    VStack(spacing: .space12) {
        DSNote("Could not reach that server. Check the address and try again.", kind: .error)
        DSNote("This connection isn't encrypted. Your password is sent in the clear.", kind: .warning)
        DSNote("Add a port (e.g. :3000).", kind: .info)
    }
    .padding(.space24)
}

#Preview("Long note, icon on the first line") {
    DSNote(L10n.TwoFactor.recoveryIntro, kind: .info, title: L10n.TwoFactor.recoveryTitle)
        .padding(.space24)
}

#Preview("Note with an action") {
    DSNote(
        "This account is locked. Account and server settings come back after you sign in again.",
        kind: .warning,
        actionTitle: "Show Lock Screen"
    ) {}
        .padding(.space24)
}

#Preview("Notes in a card") {
    VStack(spacing: .space12) {
        DSNote("Could not reach that server. Check the address and try again.", kind: .error)
        DSNote("Add a port (e.g. :3000).", kind: .info)
    }
    .padding(.space24)
    .frame(width: FormSheetMetrics.width)
    .regularCard()
}

#Preview("Notes in a sheet") {
    DSNote("That code is not right.", kind: .error)
        .padding(.space24)
        .frame(width: FormSheetMetrics.width)
        .regularSheetSurface()
        .background(Color.regularRow)
}
