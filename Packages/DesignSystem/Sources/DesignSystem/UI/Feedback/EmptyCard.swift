import SwiftUI

private enum Metrics {
    static let tileSize: CGFloat = .size56
    static let iconSize: CGFloat = .size24
    static let fade: [Gradient.Stop] = [
        .init(color: .clear, location: 0),
        .init(color: .black, location: 0.36),
        .init(color: .black, location: 0.64),
        .init(color: .clear, location: 1),
    ]
}

public struct EmptyCardIcons {
    let leading: [Image]
    let highlighted: Image
    let trailing: [Image]

    public init(leading: [Image], highlighted: Image, trailing: [Image]) {
        self.leading = leading
        self.highlighted = highlighted
        self.trailing = trailing
    }
}

public struct EmptyCard<Actions: View>: View {
    private let icons: EmptyCardIcons
    private let title: String
    private let message: String
    private let actions: () -> Actions

    public init(
        icons: EmptyCardIcons,
        title: String,
        message: String,
        @ViewBuilder actions: @escaping () -> Actions = { EmptyView() }
    ) {
        self.icons = icons
        self.title = title
        self.message = message
        self.actions = actions
    }

    public var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var card: some View {
        GuideCardSurface(padding: .space16) {
            VStack(spacing: .space24) {
                EmptyCardIconStrip(icons: icons)
                    .padding(.top, .space8)
                VStack(spacing: .space8) {
                    Text(title)
                        .type(.headline3)
                        .foregroundStyle(Color.primaryDS)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .type(.body2(.regular), style: .secondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                actions()
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.space16)
    }
}

private struct EmptyCardIconStrip: View {
    let icons: EmptyCardIcons
    @Environment(\.isRegularLayout) private var isRegularLayout

    private var plainFill: Color {
        isRegularLayout ? .backgroundPrimary : .backgroundSecondary
    }

    var body: some View {
        tile(icons.highlighted, isHighlighted: true)
            .frame(maxWidth: .infinity)
            .overlay {
                HStack(spacing: .space16) {
                    row(icons.leading)
                    Color.clear.frame(width: Metrics.tileSize)
                    row(icons.trailing)
                }
                .fixedSize()
                .mask(LinearGradient(stops: Metrics.fade, startPoint: .leading, endPoint: .trailing))
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private func row(_ images: [Image]) -> some View {
        ForEach(images.indices, id: \.self) { index in
            tile(images[index], isHighlighted: false)
        }
    }

    private func tile(_ icon: Image, isHighlighted: Bool) -> some View {
        icon
            .resizable()
            .scaledToFit()
            .frame(width: Metrics.iconSize, height: Metrics.iconSize)
            .foregroundStyle(isHighlighted ? Color.onAccent : Color.secondaryDS)
            .frame(width: Metrics.tileSize, height: Metrics.tileSize)
            .background(
                isHighlighted ? Color.accent : plainFill,
                in: RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
            )
    }
}

#Preview("With an action") {
    EmptyCard(
        icons: EmptyCardIcons(
            leading: [IconKit.film, IconKit.photo],
            highlighted: IconKit.folderFill,
            trailing: [IconKit.document, IconKit.music]
        ),
        title: "This folder is empty",
        message: "Add photos, documents, videos or anything else you want to keep here."
    ) {
        Button("Upload") {}
            .buttonStyle(.ds(.primary, width: .full))
    }
    .background(Color.backgroundPrimary)
}

#Preview("Text only, dark") {
    EmptyCard(
        icons: EmptyCardIcons(
            leading: [IconKit.document, IconKit.time],
            highlighted: IconKit.delete,
            trailing: [IconKit.restore, IconKit.photo]
        ),
        title: "The trash is empty",
        message: "Items are removed for good 30 days after they were deleted."
    )
    .background(Color.backgroundPrimary)
    .preferredColorScheme(.dark)
}
