import CoreModels
import FilesClient
import Localization

public enum TransferRemedy: Equatable, Sendable {
    case retry
    case signIn
    case openSettings
    case fixCertificate

    public var buttonTitle: String? {
        switch self {
        case .retry, .fixCertificate: nil
        case .signIn: L10n.Lock.signIn
        case .openSettings: L10n.Common.openSettings
        }
    }

    public var isExplainedAboveTheQueue: Bool {
        switch self {
        case .openSettings, .fixCertificate: true
        case .retry, .signIn: false
        }
    }
}

public extension FilesClientError {
    var transferRemedy: TransferRemedy? {
        switch self {
        case .sessionExpired: .signIn
        case .clientCertificateRequired, .clientCertificateRejected, .serverCertificateNotTrusted,
             .serverCertificateChanged: .fixCertificate
        case .forbidden(message: L10n.DownloadQueue.photosAccessDenied): .openSettings
        case .forbidden: .retry
        case .network, .offline, .timedOut, .changedOnServer, .decoding, .server, .serverMessage, .rateLimited,
             .archivePasswordRequired, .archiveInvalidPassword: nil
        }
    }
}
