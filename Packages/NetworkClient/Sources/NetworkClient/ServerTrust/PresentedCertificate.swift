import CoreModels
import CryptoKit
import Foundation
import Security

public struct PresentedCertificate: Equatable, Sendable {
    public let origin: ClientCertificateOrigin
    public let subject: String
    public let fingerprint: String
    let publicKeyHash: Data

    public init(subject: String, certificateData: Data, publicKey: Data, origin: ClientCertificateOrigin) {
        self.origin = origin
        self.subject = subject
        fingerprint = SHA256.hash(data: certificateData).map { String(format: "%02X", $0) }.joined(separator: ":")
        publicKeyHash = Data(SHA256.hash(data: publicKey))
    }

    init?(trust: SecTrust, origin: ClientCertificateOrigin) {
        guard let leaf = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first,
              let key = SecCertificateCopyKey(leaf),
              let keyBytes = SecKeyCopyExternalRepresentation(key, nil) as Data?
        else { return nil }
        self.init(
            subject: SecCertificateCopySubjectSummary(leaf) as String? ?? origin.host,
            certificateData: SecCertificateCopyData(leaf) as Data,
            publicKey: keyBytes,
            origin: origin
        )
    }
}
