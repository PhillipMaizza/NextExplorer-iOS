import Localization
import SwiftUI

private enum Constants {
    static let washOpacity: Double = 0.25
}

public struct DSChip: View {
    enum Kind: Sendable {
        case tag
        case pill
    }

    public enum Size: Sendable {
        case regular
        case small

        var textType: Typography.TextType {
            switch self {
            case .regular: .body3(.semibold)
            case .small: .caption(.semibold)
            }
        }

        var verticalPadding: CGFloat {
            switch self {
            case .regular: .space4
            case .small: .space2
            }
        }

        var minHeight: CGFloat {
            switch self {
            case .regular: .size24
            case .small: .zero
            }
        }

        var horizontalPadding: CGFloat {
            switch self {
            case .regular: .space8
            case .small: .space8
            }
        }
    }

    public enum Tone: Sendable {
        case green
        case red
        case gray
        case amber

        var text: Color {
            switch self {
            case .green: .positiveLabel
            case .red: .negativeLabel
            case .gray: .regularTagGray
            case .amber: .accentLabel
            }
        }

        var fill: Color {
            switch self {
            case .green: .positiveLabel.opacity(.opacityFaint)
            case .red: .negativeLabel.opacity(.opacityFaint)
            case .gray: .regularTagGrayFill
            case .amber: .accentLabel.opacity(.opacityFaint)
            }
        }
    }

    private let text: String
    private let tint: Color
    private let style: Typography.TextStyle
    private let kind: Kind
    private var tone: Tone?
    private var size: Size = .regular
    private var icon: Image?

    init(
        text: String,
        tint: Color = .tertiaryDS,
        style: Typography.TextStyle = .tertiary,
        kind: Kind = .tag
    ) {
        self.text = text
        self.tint = tint
        self.style = style
        self.kind = kind
    }

    private var pill: some View {
        HStack(spacing: .space4) {
            if let icon {
                icon
                    .resizable()
                    .scaledToFit()
                    .regularSquare(.iconXSmall)
                    .accessibilityHidden(true)
            }
            Text(text)
                .type(size.textType)
                .lineLimit(1)
        }
        .padding(.horizontal, size.horizontalPadding)
        .padding(.vertical, size.verticalPadding)
        .regularMinHeight(points: size.minHeight)
    }

    public init(text: String, tone: Tone, size: Size = .regular, icon: Image? = nil) {
        self.init(text: text, kind: .pill)
        self.tone = tone
        self.size = size
        self.icon = icon
    }

    public var body: some View {
        switch kind {
        case .tag:
            Text(text)
                .type(.caption(.regular), style: style)
                .padding(.horizontal, .space4)
                .padding(.vertical, .space2)
                .background(
                    RoundedRectangle(cornerRadius: .radiusXSmall, style: .continuous)
                        .fill(tint.opacity(Constants.washOpacity))
                )
                .accessibilityHidden(true)
        case .pill:
            if let tone {
                pill.foregroundStyle(tone.text)
                    .background(Capsule().fill(tone.fill))
            } else {
                pill.foregroundStyle(style.color)
                    .background(Capsule().fill(tint.opacity(.opacityWash)))
            }
        }
    }
}

public extension DSChip {
    static func admin(size: Size = .small) -> DSChip {
        DSChip(
            text: L10n.UserManagement.badgeAdmin,
            tone: .amber,
            size: size,
            icon: IconKit.shield
        )
    }
}

public struct IconChip: View {
    private typealias Size = DSChip.Size
    private let icon: Image
    private let tone: DSChip.Tone
    private let help: String

    public init(icon: Image, tone: DSChip.Tone, help: String) {
        self.icon = icon
        self.tone = tone
        self.help = help
    }

    public var body: some View {
        icon
            .resizable()
            .scaledToFit()
            .regularSquare(ActionMenuMetrics.iconSize)
            .foregroundStyle(tone.text)
            .regularSquare(Size.regular.minHeight)
            .background(Circle().fill(tone.fill))
            .contentShape(Circle())
            .help(help)
            .accessibilityElement()
            .accessibilityLabel(help)
            .accessibilityAddTraits(.isImage)
    }
}

#Preview("Tones") {
    HStack {
        DSChip(text: L10n.ActivityLog.outcomeOk, tone: .green)
        DSChip(text: L10n.ActivityLog.outcomeRefused, tone: .red)
        DSChip(text: L10n.ServerTools.notUsed, tone: .gray)
        DSChip(text: L10n.ServerTools.notUsed, tone: .amber, size: .small)
        DSChip.admin()
        DSChip(text: L10n.UserManagement.badgeAdmin, tone: .amber)
        DSChip(text: L10n.Shared.anyoneWithLink, tone: .gray, icon: IconKit.web)
    }
    .padding()
}

#Preview("Tags") {
    HStack {
        DSChip(text: "\u{2318} 4")
        DSChip(text: "1.2.0", tint: .accent, style: .link)
    }
    .padding()
}

#Preview("Pills") {
    HStack {
        DSChip(text: L10n.Common.on, tint: .positive, style: .success, kind: .pill)
        DSChip(text: L10n.Common.off, kind: .pill)
        DSChip(text: L10n.Common.never, tint: .accent, style: .link, kind: .pill)
        DSChip(text: L10n.Common.remove, tint: .negative, style: .error, kind: .pill)
    }
    .padding()
    .background(Color.regularCard)
}
