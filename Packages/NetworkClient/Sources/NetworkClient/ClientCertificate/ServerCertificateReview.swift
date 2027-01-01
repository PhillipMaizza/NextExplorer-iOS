import CoreModels

public enum ServerCertificateReview: Equatable, Sendable {
    case trusted
    case untrusted(PresentedCertificate)
    case changed(PresentedCertificate)
    case unreachable

    init(_ error: any Error) {
        self = switch error {
        case let NetworkError.untrustedServerCertificate(certificate): .untrusted(certificate)
        case let NetworkError.serverCertificateChanged(certificate): .changed(certificate)
        case NetworkError.clientCertificateRequired, NetworkError.clientCertificateRejected: .trusted
        default: .unreachable
        }
    }
}
