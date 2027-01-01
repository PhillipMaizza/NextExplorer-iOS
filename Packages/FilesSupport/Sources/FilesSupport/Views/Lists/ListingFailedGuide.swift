import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let detailsMaxWidth: CGFloat = 420
    #if os(macOS)
        static let bodyMaxWidth: CGFloat = 300
        static let maxWidth: CGFloat = 420
        static let tileSize: CGFloat = .size72
        static let spacing: CGFloat = .space12
        static let buttonIconSize: CGFloat = .size16
        static let buttonSize: DSButtonSize = .medium
        static var titleType: Typography.TextType {
            .headline3
        }

        static var bodyType: Typography.TextType {
            .body2(.regular)
        }

        static var detailType: Typography.TextType {
            .body3(.regular)
        }
    #else
        static let bodyMaxWidth = RegularGuideMetrics.bodyMaxWidth
        static let maxWidth = RegularGuideMetrics.maxWidth
        static let tileSize = RegularGuideMetrics.tileSize
        static let spacing = RegularGuideMetrics.spacing
        static let buttonIconSize: CGFloat = .size20
        static let buttonSize: DSButtonSize = .large
        static var titleType: Typography.TextType {
            RegularGuideMetrics.titleType
        }

        static var bodyType: Typography.TextType {
            RegularGuideMetrics.bodyType
        }

        static var detailType: Typography.TextType {
            .body2(.regular)
        }
    #endif
}

enum ListingFailedVariant {
    case offline, unreachable, serverProblem, noAccess, folderMissing, other

    init(_ reason: LoadFailure, network: DeviceNetwork) {
        switch reason {
        case .unreachable: self = network == .disconnected ? .offline : .unreachable
        case .serverProblem: self = .serverProblem
        case .noAccess: self = .noAccess
        case .other: self = .other
        }
    }

    var icon: Image {
        switch self {
        case .offline: IconKit.availableOffline
        case .noAccess: IconKit.lock
        case .folderMissing: IconKit.folder
        case .unreachable, .serverProblem, .other: IconKit.error
        }
    }

    var tone: EmptyGuideTile.Tone {
        self == .offline ? .accent : .negative
    }

    var title: String {
        switch self {
        case .offline: L10n.EmptyGuide.listFailedOfflineTitle
        case .unreachable: L10n.EmptyGuide.listFailedTitle
        case .serverProblem: L10n.EmptyGuide.serverProblemTitle
        case .noAccess: L10n.EmptyGuide.listFailedNoAccessTitle
        case .folderMissing: L10n.EmptyGuide.folderMissingTitle
        case .other: L10n.EmptyGuide.listFailedOtherTitle
        }
    }

    var body: String {
        switch self {
        case .offline, .unreachable: L10n.EmptyGuide.listFailedChecks
        case .serverProblem: L10n.EmptyGuide.listFailedServerBody
        case .noAccess: L10n.EmptyGuide.listFailedNoAccessBody
        case .folderMissing: L10n.EmptyGuide.folderMissingBody
        case .other: L10n.EmptyGuide.listFailedOtherBody
        }
    }

    func checks(serverHost: String?) -> [String] {
        [L10n.EmptyGuide.listFailedNetwork, L10n.EmptyGuide.listFailedVPN]
            + (serverHost.map { [L10n.EmptyGuide.listFailedServer($0)] } ?? [])
    }

    var hasChecks: Bool {
        self == .offline || self == .unreachable
    }

    var shouldOfferOffline: Bool {
        self == .offline || self == .unreachable || self == .serverProblem
    }
}

public struct ListingFailedGuide: View {
    public init(
        message: String,
        reason: LoadFailure,
        failureGuide: ListGuide? = nil,
        details: FailureDetails = .hidden,
        onDetailsTapped: @escaping () -> Void = {},
        onRetry: @escaping () -> Void
    ) {
        self.message = message
        self.reason = reason
        self.failureGuide = failureGuide
        self.details = details
        self.onDetailsTapped = onDetailsTapped
        self.onRetry = onRetry
    }

    let message: String
    let reason: LoadFailure
    var failureGuide: ListGuide?
    let details: FailureDetails
    let onDetailsTapped: () -> Void
    let onRetry: () -> Void
    @Environment(\.showOffline) private var showOffline
    @Environment(\.serverHost) private var serverHost
    @Environment(\.deviceNetwork) private var network
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    public var body: some View {
        #if os(iOS)
            if isRegularLayout {
                guide
            } else {
                GuideCard { column(isCard: true) }
            }
        #else
            guide
        #endif
    }

    private var variant: ListingFailedVariant {
        failureGuide == .folderMissing ? .folderMissing : ListingFailedVariant(reason, network: network)
    }

    private var guide: some View {
        ScrollOrCentreGuide { column(isCard: false) }
    }

    private func columnAlignment(isCard: Bool) -> HorizontalAlignment {
        #if os(iOS)
            isCard ? .leading : .center
        #else
            .leading
        #endif
    }

    private func column(isCard: Bool) -> some View {
        VStack(alignment: columnAlignment(isCard: isCard), spacing: Metrics.spacing) {
            EmptyGuideTile(icon: variant.icon, size: Metrics.tileSize, tone: variant.tone)
            #if os(iOS)
                .overlay(alignment: .topTrailing) {
                    if !isCard {
                        statusChip
                    }
                }
            #endif
            explanation(isCard: isCard)
            if isCard {
                if showsCardDetails {
                    messageDetails
                }
                buttons(isCard: true)
                    .padding(.top, .space24)
            } else {
                buttons(isCard: false)
                    .padding(.top, .space4)
                #if os(macOS)
                    messageDetails
                #else
                    statusDisclosure
                #endif
            }
        }
        .multilineTextAlignment(columnAlignment(isCard: isCard) == .center ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: isCard ? nil : Metrics.maxWidth)
        .padding(.horizontal, isCard ? .zero : .space32)
        .padding(.vertical, isCard ? .zero : .space24)
        .padding(.bottom, isCard ? .zero : .size96)
        .frame(maxWidth: isCard ? nil : .infinity, maxHeight: isCard ? nil : .infinity)
        .animation(DSMotion.stateFade, value: network)
    }

    private func explanation(isCard: Bool) -> some View {
        VStack(alignment: columnAlignment(isCard: isCard), spacing: .space8) {
            Text(variant.title)
                .type(isCard ? .headline3 : Metrics.titleType, style: .primaryOnSurface)
            Text(
                variant == .other && isCard && !showsCardDetails
                    ? L10n.EmptyGuide.listFailedOtherBodyShort
                    : variant.body
            )
            .type(isCard ? .body2(.regular) : Metrics.bodyType, style: .secondary)
            .frame(maxWidth: isCard ? nil : Metrics.bodyMaxWidth)
            if variant.hasChecks {
                checkList(isCard: isCard)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var showsCardDetails: Bool {
        variant != .folderMissing && message.firstMatch(of: ListingFailedVariant.statusCodePattern) != nil
    }

    private var status: GuideStatus? {
        variant.status(message: message)
    }

    @ViewBuilder
    private var statusChip: some View {
        if let status {
            codeChip(status.chip)
                .padding(.space2)
                .background(Color.regularCard, in: Capsule())
                .offset(x: .space12, y: -.space8)
        }
    }

    private func codeChip(_ text: String) -> some View {
        Text(text)
            .type(.body3(.semibold), style: .custom(.white))
            .padding(.horizontal, .space8)
            .padding(.vertical, .space2)
            .background(Color.negative, in: Capsule())
    }

    @ViewBuilder
    private var statusDisclosure: some View {
        if status != nil || variant == .other {
            VStack(spacing: .space8) {
                Button(action: onDetailsTapped) {
                    HStack(spacing: .space4) {
                        Text(details == .shown ? L10n.EmptyGuide.hideDetails : L10n.EmptyGuide.showDetails)
                        (details == .shown ? IconKit.chevronUp : IconKit.chevronDown)
                            .imageScale(.small)
                            .accessibilityHidden(true)
                    }
                    .type(.body2(.semibold), style: .tertiary)
                    .padding(.vertical, .space8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(DSPressableButtonStyle())
                if details == .shown {
                    if let status {
                        HStack(spacing: .space8) {
                            codeChip(status.chip)
                            if let name = status.name {
                                Text(name)
                                    .type(Metrics.detailType, style: .secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if variant == .other {
                        Text(message)
                            .type(Metrics.detailType, style: .secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var messageDetails: some View {
        if let code = message.firstMatch(of: ListingFailedVariant.statusCodePattern) {
            HStack(spacing: .space12) {
                DSChip(text: String(code.1), tone: .red)
                Text(message.replacing(ListingFailedVariant.statusCodePattern, with: ""))
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space16)
            .background(Color.regularRow, in: RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous))
            .frame(maxWidth: Metrics.detailsMaxWidth, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            DSNote(message, kind: variant == .offline ? .warning : .error)
                .frame(maxWidth: Metrics.detailsMaxWidth, alignment: .leading)
        }
    }

    private func checkList(isCard: Bool) -> some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: .space8, verticalSpacing: .space4) {
            ForEach(Array(variant.checks(serverHost: serverHost).enumerated()), id: \.offset) { index, check in
                GridRow {
                    Text(L10n.EmptyGuide.listFailedStep(index + 1))
                    Text(check)
                }
            }
        }
        .type(isCard ? .body2(.regular) : Metrics.bodyType, style: .primaryOnSurface)
    }

    @ViewBuilder
    private func buttons(isCard: Bool) -> some View {
        if isCard {
            HStack(spacing: .space8) {
                GuideButton(L10n.Common.retry, action: onRetry)
                if variant.shouldOfferOffline, let showOffline {
                    GuideButton(L10n.EmptyGuide.openOffline, role: .tertiary) { showOffline() }
                }
            }
            .padding(.top, .space8)
        } else {
            regularButtons
        }
    }

    private var regularButtons: some View {
        HStack(spacing: .space12) {
            Button(L10n.Common.retry, action: onRetry)
                .buttonStyle(.ds(.primary, size: Metrics.buttonSize))
            if variant.shouldOfferOffline, let showOffline {
                Button {
                    showOffline()
                } label: {
                    Label {
                        Text(L10n.EmptyGuide.openOffline)
                    } icon: {
                        IconKit.availableOffline
                            .resizable()
                            .scaledToFit()
                            .frame(width: Metrics.buttonIconSize, height: Metrics.buttonIconSize)
                    }
                    .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.ds(.secondary, size: Metrics.buttonSize))
            }
        }
    }
}

private struct GuidePreview: View {
    let reason: LoadFailure
    var network: DeviceNetwork = .connected
    var failureGuide: ListGuide?
    var details = FailureDetails.hidden
    let message: String

    var body: some View {
        ListingFailedGuide(message: message, reason: reason, failureGuide: failureGuide, details: details) {}
            .environment(\.serverHost, SampleServer.host)
            .environment(\.showOffline, SectionOpener {})
            .environment(\.deviceNetwork, network)
            .frame(width: 900, height: 600)
            .background(Color.regularCard)
            .regularPalette()
    }
}

#Preview("Couldn't reach the server") {
    GuidePreview(reason: .unreachable, message: L10n.Error.offline)
}

#Preview("Offline, dark") {
    GuidePreview(reason: .unreachable, network: .disconnected, message: L10n.Error.offline)
        .preferredColorScheme(.dark)
}

#Preview("Server problem") {
    GuidePreview(reason: .serverProblem, message: L10n.Error.server(503))
}

#Preview("No access") {
    GuidePreview(reason: .noAccess, message: L10n.Error.forbidden)
}

#Preview("Folder missing") {
    GuidePreview(reason: .other, failureGuide: .folderMissing, message: L10n.Error.server(404))
}

#Preview("Folder missing, details shown") {
    GuidePreview(reason: .other, failureGuide: .folderMissing, details: .shown, message: L10n.Error.server(404))
}

#Preview("Other, dark") {
    GuidePreview(reason: .other, message: L10n.Error.decoding)
        .preferredColorScheme(.dark)
}
