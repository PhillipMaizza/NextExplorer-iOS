import SwiftUI

public extension EnvironmentValues {
    @Entry var regularInsetFill = Color.regularRow
}

public extension View {
    func regularSheetSurface() -> some View {
        presentationBackground(Color.regularCard)
    }
}

enum DSGlyphAlignment {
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
    }

    public enum ActionStyle: Sendable {
        case button
        case link
    }

    public enum Alignment: Sendable {
        case leading
        case center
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
        self.icon = icon
        self.action = actionTitle.map { ($0, action) }
    }

    private enum ActionPlacement {
        case trailing
        case below
    }

    public var body: some View {
        Group {
            if action == nil {
                content(placement: .below)
            } else {
                ViewThatFits(in: .horizontal) {
                    content(placement: .trailing)
                    content(placement: .below)
                }
            }
        }
        .frame(maxWidth: alignment == .center ? Constants.centeredMaxWidth : nil)
        .padding(surface == .tinted ? .space12 : .zero)
        .background(
            RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                .fill(surface == .tinted ? kind.tint.opacity(.opacityTint) : .clear)
        )
        .accessibilityElement(children: action == nil ? .combine : .contain)
    }

    private func isCentred(_ placement: ActionPlacement) -> Bool {
        if placement == .trailing {
            return true
        }
        return title == nil && action == nil
    }

    private func content(placement: ActionPlacement) -> some View {
        HStack(
            alignment: isCentred(placement) ? .center : .firstTextBaseline,
            spacing: .space8
        ) {
            if alignment == .leading, surface != .text {
                (icon ?? kind.icon)
                    .iconFrame(surface == .plain ? .iconXSmall : .iconSmall)
                    .foregroundStyle(kind.tint)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + DSGlyphAlignment.baselineDrop }
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: .space4) {
                if let title {
                    Text(title).type(.body2(.semibold))
                }
                Text(text)
                    .type(.body3(.regular), style: textStyle)
                    .multilineTextAlignment(alignment == .center ? .center : .leading)
                    .fixedSize(horizontal: placement == .trailing, vertical: true)
                if let action, placement == .below {
                    if screen.usesPadDesign {
                        HStack(spacing: .zero) {
                            Spacer(minLength: .zero)
                            actionButton(action).fixedSize()
                        }
                        .padding(.top, .space12)
                    } else {
                        actionButton(action).fixedSize()
                            .padding(.top, .space4)
                    }
                }
            }
            .frame(maxWidth: placement == .trailing || alignment == .center ? nil : .infinity, alignment: .leading)
            if let action, placement == .trailing {
                Spacer(minLength: .space8)
                actionButton(action).fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
    }

    private var textStyle: Typography.TextStyle {
        switch surface {
        case .text: .custom(kind.textTint)
        case .tinted, .plain: title == nil ? .primaryOnSurface : .secondary
        }
    }

    @ViewBuilder
    private func actionButton(_ action: (title: String, run: () -> Void)) -> some View {
        switch actionStyle {
        case .button:
            Button(action.title, action: action.run)
                .buttonStyle(.regularDS(.primary, size: .small))
        case .link:
            Button(action: action.run) {
                Text(action.title).type(.body3(.semibold), style: .link)
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }
}

extension DSNote.Kind {
    var icon: Image {
        switch self {
        case .error: IconKit.errorFill
        case .warning: IconKit.warningFill
        case .info: IconKit.infoFill
        case .success: IconKit.checkmarkCircleFill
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
        case .error: .negative
        case .warning: .attention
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
