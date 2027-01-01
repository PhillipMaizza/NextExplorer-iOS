import CoreModels
import Foundation
@testable import NetworkClient
import Testing
import TestUtils

struct ServerCertificateReviewTests {
    private static let certificate = PresentedCertificate(
        subject: TestHost.server,
        certificateData: Data("certificate".utf8),
        publicKey: Data("key".utf8),
        origin: ClientCertificateOrigin(host: TestHost.server, port: 443)
    )

    @Test("Only an answer about the server's own certificate asks for trust", arguments: [
        (NetworkError.untrustedServerCertificate(certificate), ServerCertificateReview.untrusted(certificate)),
        (.serverCertificateChanged(certificate), .changed(certificate)),
        (.clientCertificateRequired, .trusted),
        (.clientCertificateRejected, .trusted),
        (.offline, .unreachable),
        (.timedOut, .unreachable),
    ])
    func review(error: NetworkError, expected: ServerCertificateReview) {
        #expect(ServerCertificateReview(error) == expected)
    }
}
