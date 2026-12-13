import CoreModels
import Foundation
import Security

public struct PinnedServerTrustEvaluator: ServerTrustEvaluating {
    private let store: TrustedServerStore

    public init(store: TrustedServerStore) {
        self.store = store
    }

    public func evaluate(_ challenge: URLAuthenticationChallenge) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?)
    {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = space.serverTrust else {
            return (.performDefaultHandling, nil)
        }
        return decide(trust: trust, origin: ClientCertificateOrigin(protectionSpace: space))
    }

    func decide(
        trust: SecTrust,
        origin: ClientCertificateOrigin
    ) -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if SecTrustEvaluateWithError(trust, nil) {
            return (.performDefaultHandling, nil)
        }
        guard let certificate = PresentedCertificate(trust: trust, origin: origin) else {
            return (.performDefaultHandling, nil)
        }
        if store.isTrusted(certificate) {
            return (.useCredential, URLCredential(trust: trust))
        }
        store.record(store.hasPin(for: origin) ? .changed(certificate) : .untrusted(certificate))
        return (.performDefaultHandling, nil)
    }
}
