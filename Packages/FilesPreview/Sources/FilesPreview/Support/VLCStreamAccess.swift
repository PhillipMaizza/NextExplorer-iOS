import Dependencies
import Foundation
import NetworkClient

enum VLCStreamAccess {
    static func isBlockedByClientCertificate(_ url: URL) -> Bool {
        @Dependency(\.clientCertificateClient) var certificates
        return !url.isFileURL && certificates.hasCertificate(url)
    }
}
