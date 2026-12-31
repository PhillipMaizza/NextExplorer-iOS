import Localization
import SwiftUI

public struct DSChip: View {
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
            case .green: .positiveText
            case .red: .negativeText
            case .gray: .regularTagGray
            case .amber: .accentText
            }
        }

        var fill: Color {
            switch self {
            case .green: .positiveText.opacity(.opacityFaint)
            case .red: .negativeText.opacity(.opacityFaint)
            case .gray: .regularTagGrayFill
            case .amber: .accent.opacity(.opacityWash)
            }
        }
    }

    private let text: String
    private let tone: Tone
    private let size: Size
    private let icon: Image?

    public init(text: String, tone: Tone, size: Size = .regular, icon: Image? = nil) {
        self.text = text
        self.tone = tone
        self.size = size
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: .space4) {
            if let icon {
                icon
                    .resizable()
                    .scaledToFit()
                    .regularSquare(.size12)
                    .accessibilityHidden(true)
            }
            Text(text)
                .type(size.textType)
                .lineLimit(1)
        }
        .padding(.horizontal, size.horizontalPadding)
        .padding(.vertical, size.verticalPadding)
        .regularMinHeight(points: size.minHeight)
        .foregroundStyle(tone.text)
        .background(Capsule().fill(tone.fill))
        .glowsWhenRedacted()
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
