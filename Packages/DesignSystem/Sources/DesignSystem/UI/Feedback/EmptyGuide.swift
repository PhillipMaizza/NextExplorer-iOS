import SwiftUI

public extension EnvironmentValues {
    @Entry var guideTileSize: CGFloat?
}

#if os(iOS)
    public enum RegularGuideMetrics {
        public static let tileSize: CGFloat = .size112
        public static let spacing: CGFloat = .space16
        public static let maxWidth: CGFloat = .dialogWidthLarge
        public static let bodyMaxWidth: CGFloat = .dialogWidthMedium
        public static var titleType: Typography.TextType {
            .headline2
        }

        public static var bodyType: Typography.TextType {
            .subtitle1
        }
    }
#endif

private enum Metrics {
    static let cardTileSize: CGFloat = .size44
    static let tileIconRatio: CGFloat = 0.4375
    static let bulletIconBaselineDrop: CGFloat = 5
}

public struct EmptyGuide<Art: View, Detail: View, Actions: View>: View {
    private let title: String
    private let isEmbedded: Bool
    private let art: () -> Art
    private let detail: () -> Detail
    private let actions: () -> Actions

    public init(
        title: String,
        isEmbedded: Bool = false,
        @ViewBuilder art: @escaping () -> Art,
        @ViewBuilder detail: @escaping () -> Detail,
        @ViewBuilder actions: @escaping () -> Actions = { EmptyView() }
    ) {
        self.title = title
        self.isEmbedded = isEmbedded
        self.art = art
        self.detail = detail
        self.actions = actions
    }

    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    public var body: some View {
        #if os(macOS)
            wide
        #elseif os(iOS)
            if isEmbedded {
                GuideCardSurface(padding: .space16) { cardContent }
            } else if isRegularLayout {
                VStack(alignment: .center, spacing: RegularGuideMetrics.spacing) {
                    art()
                        .environment(\.guideTileSize, RegularGuideMetrics.tileSize)
                    VStack(spacing: .space8) {
                        Text(title)
                            .type(RegularGuideMetrics.titleType, style: .primaryOnSurface)
                            .accessibilityAddTraits(.isHeader)
                        Group {
                            detail()
                            actions()
                        }
                        .frame(maxWidth: RegularGuideMetrics.bodyMaxWidth)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: RegularGuideMetrics.maxWidth)
                .padding(.horizontal, .space32)
                .padding(.vertical, .space24)
                .padding(.bottom, .size96)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                GuideCard { cardContent }
            }
        #endif
    }

    private var cardContent: some View {
        VStack(spacing: .space24) {
            VStack(spacing: .space16) {
                art().padding(.top, .space8)
                VStack(spacing: .space8) {
                    header(.headline3)
                    detail()
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if Actions.self != EmptyView.self {
                VStack(spacing: .space8) { actions() }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var wide: some View {
        HStack(spacing: .space48) {
            art()
            text
        }
        .padding(.space40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: .space12) {
            header(.headline2)
            detail()
            actions()
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func header(_ type: Typography.TextType) -> some View {
        Text(title)
            .type(type, style: .primaryOnSurface)
            .accessibilityAddTraits(.isHeader)
    }
}

public struct EmptyGuideTile: View {
    public enum Tone: Sendable {
        case accent
        case negative
        case positive
        case neutral

        var fill: Color {
            switch self {
            case .accent: .accent
            case .negative: .negative
            case .positive: .positive
            case .neutral: .secondaryDS
            }
        }

        var glyph: Color {
            switch self {
            case .accent: .accentText
            case .negative: .negativeText
            case .positive: .positiveText
            case .neutral: .primaryDS
            }
        }
    }

    public static let cardSize: CGFloat = Metrics.cardTileSize

    private let icon: Image
    private let size: CGFloat
    private let tone: Tone
    @Environment(\.guideTileSize) private var cardSize

    public init(icon: Image, size: CGFloat = .size96, tone: Tone = .accent) {
        self.icon = icon
        self.size = size
        self.tone = tone
    }

    public var body: some View {
        let size = cardSize ?? size
        icon
            .resizable()
            .scaledToFit()
            .frame(width: size * Metrics.tileIconRatio, height: size * Metrics.tileIconRatio)
            .foregroundStyle(tone.glyph)
            .frame(width: size, height: size)
            .background(
                tone.fill.opacity(.opacityWash),
                in: RoundedRectangle(cornerRadius: size * .tileCornerRatio, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

public struct EmptyGuideBullet: View {
    private let icon: Image
    private let text: String
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #else
        private let isRegularLayout = true
    #endif

    public init(icon: Image, text: String) {
        self.icon = icon
        self.text = text
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: .space8) {
            #if os(macOS)
                icon
                    .resizable()
                    .scaledToFit()
                    .regularSquare(.size16)
                    .foregroundStyle(Color.secondaryDS)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + Metrics.bulletIconBaselineDrop
                    }
                    .accessibilityHidden(true)
            #endif
            Text(text)
                .type(guideBodyType(isRegularLayout: isRegularLayout), style: .secondary)
        }
    }
}

#if os(macOS)
    #Preview("Empty guide") {
        EmptyGuide(title: "Trash is empty") {
            EmptyGuideTile(icon: IconKit.delete)
        } detail: {
            EmptyGuideBullet(icon: IconKit.time, text: "Items stay here for 30 days.")
            EmptyGuideBullet(icon: IconKit.restore, text: "Restore puts an item back where it was.")
        }
        .background(Color.regularCard)
        .previewCanvas(.settingsPane)
    }

    #Preview("Empty guide, largest text, dark") {
        EmptyGuide(title: "Nothing shared with you") {
            EmptyGuideTile(icon: IconKit.link)
        } detail: {
            Text(verbatim: "Files people share with you show up here.")
                .type(.body1(.regular), style: .secondary)
        }
        .background(Color.regularCard)
        .previewCanvas(.settingsPane)
        .regularTextScale(TextScale.range.upperBound)
        .environment(\.colorScheme, .dark)
    }
#elseif os(iOS)
    #Preview("Empty guide") {
        EmptyGuide(title: "The trash is empty") {
            EmptyGuideTile(icon: IconKit.delete, size: .size64)
        } detail: {
            EmptyGuideBullet(icon: IconKit.time, text: "Items stay here for 30 days.")
            EmptyGuideBullet(icon: IconKit.restore, text: "Restore puts an item back where it was.")
        }
        .background(Color.backgroundPrimary)
    }

    #Preview("Empty guide, dark") {
        EmptyGuide(title: "Nothing shared with you yet") {
            EmptyGuideTile(icon: IconKit.link, size: .size64)
        } detail: {
            Text(verbatim: "Links other people share with you show up here.")
                .type(.body1(.regular), style: .secondary)
        }
        .background(Color.backgroundPrimary)
        .preferredColorScheme(.dark)
    }
#endif

public struct GuideButton: View {
    public enum Role: Sendable {
        case primary
        case secondary
        case tertiary

        var regularStyle: DSButtonStyle {
            switch self {
            case .primary: .primary
            case .secondary, .tertiary: .secondary
            }
        }
    }

    private let title: String
    private let role: Role
    private let action: () -> Void

    public init(_ title: String, role: Role = .primary, action: @escaping () -> Void) {
        self.title = title
        self.role = role
        self.action = action
    }

    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    public var body: some View {
        #if os(iOS)
            if isRegularLayout {
                regular
            } else {
                Button(title, action: action)
                    .buttonStyle(.ds(phoneStyle, width: .full))
            }
        #else
            regular
        #endif
    }

    private var regular: some View {
        Button(title, action: action)
            .buttonStyle(.ds(role.regularStyle))
    }

    private var phoneStyle: DSButtonStyle {
        switch role {
        case .primary: .primary
        case .secondary: .secondary
        case .tertiary: .tertiary
        }
    }
}

public struct GuideCard<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        ScrollView {
            GuideCardSurface(padding: .space16, content: content)
                .padding(.space16)
        }
        .defaultScrollAnchor(.center, for: .alignment)
    }
}

struct GuideCardSurface<Content: View>: View {
    let padding: CGFloat
    @ViewBuilder let content: () -> Content
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        content()
            .environment(\.guideTileSize, Metrics.cardTileSize)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(
                isRegularLayout ? colorScheme.surfaceFill(isRegular: true) : .clear,
                in: RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
            )
    }
}

public struct GuideBody: View {
    private let text: String
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .type(textType, style: .secondary)
    }

    private var textType: Typography.TextType {
        #if os(iOS)
            guideBodyType(isRegularLayout: isRegularLayout)
        #else
            guideBodyType(isRegularLayout: true)
        #endif
    }
}

private func guideBodyType(isRegularLayout: Bool) -> Typography.TextType {
    #if os(iOS)
        if isRegularLayout {
            RegularGuideMetrics.bodyType
        } else {
            .body2(.regular)
        }
    #else
        .body1(.regular)
    #endif
}

public extension View {
    func guideAlignment(isGuideShown: Bool) -> some View {
        defaultScrollAnchor(isGuideShown ? .center : .top, for: .alignment)
    }
}
