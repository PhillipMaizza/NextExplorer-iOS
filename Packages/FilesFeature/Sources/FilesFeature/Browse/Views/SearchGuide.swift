import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let maxWidth: CGFloat = 560
    #if os(macOS)
        static let tileSize: CGFloat = .size72
        static let spacing: CGFloat = .space12
        static var titleType: Typography.TextType {
            .headline3
        }

        static var tipType: Typography.TextType {
            .body2(.regular)
        }

        static let buttonSize: DSButtonSize = .medium
    #else
        static let tileSize: CGFloat = .size96
        static let spacing: CGFloat = .space16
        static var titleType: Typography.TextType {
            .headline2
        }

        static var tipType: Typography.TextType {
            .subtitle1
        }

        static let buttonSize: DSButtonSize = .large
    #endif
}

struct SearchGuide<Actions: View>: View {
    let icon: Image
    var tone: EmptyGuideTile.Tone = .accent
    let title: String
    let tip: String
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                column
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var column: some View {
        VStack(spacing: Metrics.spacing) {
            EmptyGuideTile(icon: icon, size: Metrics.tileSize, tone: tone)
            VStack(spacing: Metrics.spacing) {
                Text(title)
                    .type(Metrics.titleType, style: .primaryOnSurface)
                Text(tip)
                    .type(Metrics.tipType, style: .secondary)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: .space12) {
                actions()
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: Metrics.maxWidth)
        .padding(.horizontal, .space32)
        .padding(.vertical, .space24)
    }
}

struct SearchGuideButton: View {
    let title: String
    var icon: Image?
    var isPrimary = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if let icon {
                Label { Text(title) } icon: { icon }
                    .labelStyle(.titleAndIcon)
            } else {
                Text(title)
            }
        }
        .buttonStyle(.regularDS(isPrimary ? .primary : .secondary, size: Metrics.buttonSize))
    }
}

#Preview("No matches") {
    SearchGuide(
        icon: IconKit.search,
        title: L10n.EmptyGuide.searchNoMatchesTitle("invoice"),
        tip: L10n.EmptyGuide.searchNoMatchesTip
    ) {
        SearchGuideButton(title: L10n.Browse.searchEverywhere, icon: IconKit.search) {}
    }
    .frame(width: 900, height: 600)
    .background(Color.regularCard)
    .regularPalette()
}

#Preview("Failed, dark") {
    SearchGuide(
        icon: IconKit.warning,
        tone: .negative,
        title: L10n.EmptyGuide.searchFailedTitle,
        tip: L10n.Browse.searchFailed
    ) {
        SearchGuideButton(title: L10n.Common.retry) {}
        SearchGuideButton(title: L10n.EmptyGuide.clearSearch, isPrimary: false) {}
    }
    .frame(width: 900, height: 600)
    .background(Color.regularCard)
    .regularPalette()
    .preferredColorScheme(.dark)
}
