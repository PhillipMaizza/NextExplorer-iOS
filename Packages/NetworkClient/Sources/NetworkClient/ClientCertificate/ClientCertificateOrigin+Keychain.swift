import CoreModels
import Foundation

extension ClientCertificateOrigin {
    init(protectionSpace: URLProtectionSpace) {
        self.init(host: protectionSpace.host, port: protectionSpace.port)
    }

    var keychainKey: String {
        "clientIdentity.\(host):\(port)"
    }
}
