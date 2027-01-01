import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let chevron: CGFloat = 9
    static let chevronOpenAngle: Double = 90
}

public struct ShareLinkField: View {
    let share: Share
    let serverURL: URL
    var showsDirectLink = false
    let onCopied: (String) -> Void

    @State private var directDisclosure = DisclosureState.collapsed
    @State private var pickedChoice = DirectLinkChoice.openInBrowser
    @Environment(\.layoutDirection) private var layoutDirection

    private var directChoices: [DirectLinkChoice] {
        showsDirectLink ? share.directLinkChoices : []
    }

    private var openAngle: Double {
        layoutDirection == .rightToLeft ? -Metrics.chevronOpenAngle : Metrics.chevronOpenAngle
    }

    private var directChoice: DirectLinkChoice? {
        directChoices.contains(pickedChoice) ? pickedChoice : directChoices.first
    }

    public init(share: Share, serverURL: URL, showsDirectLink: Bool = false, onCopied: @escaping (String) -> Void) {
        self.share = share
        self.serverURL = serverURL
        self.showsDirectLink = showsDirectLink
        self.onCopied = onCopied
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .space12) {
            VStack(alignment: .leading, spacing: .space8) {
                Text(L10n.Shared.link)
                    .type(.caption(.semibold), style: .secondary)
                CopyField(attributed(share.shareLink(serverURL: serverURL)), copyLabel: L10n.Shared.copyLink) {
                    onCopied(share.copyShareLink(serverURL: serverURL))
                }
            }
            if let directChoice {
                disclosure
                if directDisclosure.isExpanded {
                    direct(directChoice)
                        .transition(.opacity)
                }
            }
        }
        .padding(.horizontal, .space12)
        .padding(.vertical, .space16)
        .regularGroupedRows()
    }

    private var disclosure: some View {
        Button {
            withAnimation(DSMotion.contentReveal) { directDisclosure.toggle() }
        } label: {
            HStack(spacing: .space4) {
                IconKit.chevronRight
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.chevron, height: Metrics.chevron)
                    .rotationEffect(.degrees(directDisclosure.isExpanded ? openAngle : .zero))
                Text(share.directLinkTitle)
                    .type(.body3(.semibold))
            }
            .foregroundStyle(Color.accentText)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(directDisclosure.isExpanded ? .isSelected : [])
    }

    private func direct(_ choice: DirectLinkChoice) -> some View {
        VStack(alignment: .leading, spacing: .space12) {
            if directChoices.count > 1 {
                DSSegmentedControl(
                    L10n.CreateShare.directLinkMode,
                    options: directChoices,
                    selection: choice,
                    onSelect: { pickedChoice = $0 }
                ) { $0.title }
            }
            CopyField(
                attributed(share.directLink(serverURL: serverURL, mode: choice.mode)),
                copyLabel: share.copyLinkTitle
            ) {
                onCopied(share.copyDirectLink(serverURL: serverURL, mode: choice.mode))
            }
            Text(share.directLinkHint)
                .type(.caption(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func attributed(_ link: String) -> AttributedString {
        var text = AttributedString(link)
        text.foregroundColor = Color.secondaryDS
        if let range = text.range(of: share.shareToken, options: .backwards) {
            text[range].inlinePresentationIntent = .stronglyEmphasized
            text[range].foregroundColor = Color.primaryDS
        }
        return text
    }
}

#Preview("Link field") {
    VStack(spacing: .space16) {
        ShareLinkField(
            share: Share.previewSharedByMe[0],
            serverURL: sharedPreviewServerURL,
            showsDirectLink: true
        ) { _ in }
        ShareLinkField(share: Share.previewSharedWithMe[0], serverURL: sharedPreviewServerURL) { _ in }
    }
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}
