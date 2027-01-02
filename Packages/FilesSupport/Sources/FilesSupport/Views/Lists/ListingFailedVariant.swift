import CoreModels
import DesignSystem
import Localization
import SwiftUI

enum ListingFailedVariant {
    case offline, unreachable, serverProblem, noAccess, clientCertificate, sessionExpired, folderMissing, other

    var noteKind: DSNote.Kind {
        switch self {
        case .offline: .warning
        case .unreachable, .serverProblem, .noAccess, .clientCertificate, .sessionExpired, .folderMissing,
             .other: .error
        }
    }

    var retryStyle: DSButtonStyle {
        switch self {
        case .sessionExpired: .secondary
        case .offline, .unreachable, .serverProblem, .noAccess, .clientCertificate, .folderMissing, .other: .primary
        }
    }

    init(_ reason: LoadFailure, network: DeviceNetwork, canSignInAgain: Bool = false) {
        switch reason {
        case .unreachable: self = network == .disconnected ? .offline : .unreachable
        case .serverProblem: self = .serverProblem
        case .noAccess: self = .noAccess
        case .clientCertificate: self = .clientCertificate
        case .sessionExpired: self = canSignInAgain ? .sessionExpired : .other
        case .other: self = .other
        }
    }

    var icon: Image {
        switch self {
        case .offline: IconKit.availableOffline
        case .noAccess, .sessionExpired: IconKit.lock
        case .clientCertificate: IconKit.singleSignOn
        case .folderMissing: IconKit.folder
        case .unreachable, .serverProblem, .other: IconKit.error
        }
    }

    var tone: EmptyGuideTile.Tone {
        .negative
    }

    var title: String {
        switch self {
        case .offline: L10n.EmptyGuide.listFailedOfflineTitle
        case .unreachable: L10n.EmptyGuide.listFailedTitle
        case .serverProblem: L10n.EmptyGuide.serverProblemTitle
        case .noAccess: L10n.EmptyGuide.listFailedNoAccessTitle
        case .clientCertificate: L10n.EmptyGuide.listFailedCertificateTitle
        case .sessionExpired: L10n.EmptyGuide.sessionExpiredTitle
        case .folderMissing: L10n.EmptyGuide.folderMissingTitle
        case .other: L10n.EmptyGuide.listFailedOtherTitle
        }
    }

    func body(message: String) -> String {
        switch self {
        case .offline: L10n.EmptyGuide.listFailedOfflineBody
        case .unreachable: L10n.EmptyGuide.listFailedChecks
        case .serverProblem: L10n.EmptyGuide.listFailedServerBody
        case .noAccess: L10n.EmptyGuide.listFailedNoAccessBody
        case .clientCertificate: message
        case .sessionExpired: L10n.Lock.subtitle
        case .folderMissing: L10n.EmptyGuide.folderMissingBody
        case .other: L10n.EmptyGuide.listFailedOtherBody
        }
    }

    func checks(serverHost: String?) -> [String] {
        [L10n.EmptyGuide.listFailedNetwork, L10n.EmptyGuide.listFailedVPN]
            + (serverHost.map { [L10n.EmptyGuide.listFailedServer($0)] } ?? [])
    }

    var hasChecks: Bool {
        self == .unreachable
    }

    var needsGoingBack: Bool {
        self == .folderMissing || self == .noAccess
    }

    var shouldOfferOffline: Bool {
        self == .offline || self == .unreachable || self == .serverProblem
    }
}
