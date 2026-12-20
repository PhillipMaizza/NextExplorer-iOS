import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    #if os(macOS)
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
        static let maxWidth: CGFloat = 620
        static let tileSize: CGFloat = .size112
        static let spacing: CGFloat = .space16
        static let buttonIconSize: CGFloat = .size20
        static let buttonSize: DSButtonSize = .large
        static var titleType: Typography.TextType {
            .headline2
        }

        static var bodyType: Typography.TextType {
            .subtitle1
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
        case .offline: IconKit.regularSidebarOffline
        case .noAccess: IconKit.lock
        case .folderMissing: IconKit.folder
        case .unreachable, .serverProblem, .other: IconKit.warning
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
    public init(message: String, reason: LoadFailure, failureGuide: ListGuide? = nil, onRetry: @escaping () -> Void) {
        self.message = message

        self.reason = reason

        self.failureGuide = failureGuide

        self.onRetry = onRetry
    }

    let message: String
    let reason: LoadFailure
    var failureGuide: ListGuide?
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

    private func column(isCard: Bool) -> some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            EmptyGuideTile(icon: variant.icon, size: Metrics.tileSize, tone: variant.tone)
            VStack(alignment: .leading, spacing: .space8) {
                Text(variant.title)
                    .type(isCard ? .headline3 : Metrics.titleType, style: .primaryOnSurface)
                Text(variant.body)
                    .type(isCard ? .body2(.regular) : Metrics.bodyType, style: .secondary)
                if variant.hasChecks {
                    checkList(isCard: isCard)
                }
            }
            .accessibilityElement(children: .combine)
            if isCard {
                if message.firstMatch(of: Self.statusCodePattern) != nil {
                    details
                }
                buttons(isCard: true)
                    .padding(.top, .space24)
            } else {
                buttons(isCard: false)
                    .padding(.top, .space4)
                #if os(iOS)
                    if message.firstMatch(of: Self.statusCodePattern) != nil {
                        details
                    }
                #else
                    details
                #endif
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: isCard ? nil : Metrics.maxWidth, alignment: .leading)
        .padding(.horizontal, isCard ? .zero : .space32)
        .padding(.vertical, isCard ? .zero : .space24)
        .animation(DSMotion.stateFade, value: network)
    }

    private static let statusCodePattern = /\s*\((\d{3})\)/

    @ViewBuilder
    private var details: some View {
        if let code = message.firstMatch(of: Self.statusCodePattern) {
            HStack(spacing: .space12) {
                DSChip(text: String(code.1), tone: .red)
                Text(message.replacing(Self.statusCodePattern, with: ""))
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space16)
            .background(Color.regularRow, in: RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous))
            .accessibilityElement(children: .combine)
        } else {
            DSNote(message, kind: variant == .offline ? .warning : .error)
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
                .buttonStyle(.regularDS(.primary, size: Metrics.buttonSize))
            if variant.shouldOfferOffline, let showOffline {
                Button {
                    showOffline()
                } label: {
                    Label {
                        Text(L10n.EmptyGuide.openOffline)
                    } icon: {
                        IconKit.regularSidebarOffline
                            .resizable()
                            .scaledToFit()
                            .frame(width: Metrics.buttonIconSize, height: Metrics.buttonIconSize)
                    }
                    .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.regularDS(.outline, size: Metrics.buttonSize))
            }
        }
    }
}

private struct GuidePreview: View {
    let reason: LoadFailure
    var network: DeviceNetwork = .connected
    var failureGuide: ListGuide?
    let message: String

    var body: some View {
        ListingFailedGuide(message: message, reason: reason, failureGuide: failureGuide) {}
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

#Preview("Other, dark") {
    GuidePreview(reason: .other, message: L10n.Error.decoding)
        .preferredColorScheme(.dark)
}
