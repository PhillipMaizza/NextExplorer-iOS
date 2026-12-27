import CoreModels
import FilesClient
import Localization

public enum TransferRemedy: Equatable, Sendable {
    case retry
    case signIn
    case openSettings
    case addCertificate
    case fixCertificate

    public var buttonTitle: String? {
        switch self {
        case .retry: nil
        case .signIn: L10n.Lock.signIn
        case .openSettings: L10n.Common.openSettings
        case .addCertificate: L10n.Login.addClientCertificate
        case .fixCertificate: L10n.Transfers.reviewCertificate
        }
    }

    public var isExplainedAboveTheQueue: Bool {
        switch self {
        case .openSettings, .addCertificate, .fixCertificate: true
        case .retry, .signIn: false
        }
    }
}

public extension FilesClientError {
    var transferRemedy: TransferRemedy? {
        switch self {
        case .sessionExpired: .signIn
        case .clientCertificateRequired, .clientCertificateRejected: .addCertificate
        case .serverCertificateNotTrusted, .serverCertificateChanged: .fixCertificate
        case .forbidden(message: L10n.DownloadQueue.photosAccessDenied): .openSettings
        case .forbidden: .retry
        case .network, .offline, .timedOut, .changedOnServer, .decoding, .server, .serverMessage, .rateLimited,
             .archivePasswordRequired, .archiveInvalidPassword: nil
        }
    }
}
