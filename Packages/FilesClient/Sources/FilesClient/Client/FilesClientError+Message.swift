import CoreModels
import Localization

public extension FilesClientError {
    var userMessage: String {
        switch self {
        case .sessionExpired: L10n.Error.sessionExpired
        case let .forbidden(message): message ?? L10n.Error.forbidden
        case .rateLimited: L10n.Error.rateLimited
        case .network: L10n.Error.network
        case .offline: L10n.Error.offline
        case .timedOut: L10n.Error.timedOut
        case .changedOnServer: L10n.Error.changedOnServer
        case .decoding: L10n.Error.decoding
        case let .server(statusCode): L10n.Error.server(statusCode)
        case let .serverMessage(_, message): message
        case .clientCertificateRequired: L10n.Error.clientCertificateRequired
        case .clientCertificateRejected: L10n.Error.clientCertificateRejected
        case .serverCertificateNotTrusted: L10n.Error.serverCertificateNotTrusted
        case .serverCertificateChanged: L10n.Error.serverCertificateChanged
        case .archivePasswordRequired: L10n.Browse.archivePasswordMessage
        case .archiveInvalidPassword: L10n.Browse.archivePasswordInvalid
        }
    }
}

public extension FilesClientError {
    func message(titled title: String) -> String {
        "\(title)\n\(userMessage)"
    }
}

public extension DataPhase {
    static func failure(_ error: FilesClientError, message: String? = nil) -> DataPhase {
        .failed(message ?? error.userMessage, reason: error.loadFailure)
    }
}
