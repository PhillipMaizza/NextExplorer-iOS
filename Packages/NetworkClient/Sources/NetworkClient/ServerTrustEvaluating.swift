import Foundation

public protocol ServerTrustEvaluating: Sendable {
    func evaluate(_ challenge: URLAuthenticationChallenge) async
        -> (URLSession.AuthChallengeDisposition, URLCredential?)
}

/// Defers to standard system trust evaluation. The app itself uses `PinnedServerTrustEvaluator`,
/// which only adds the servers the person chose to trust.
public struct DefaultServerTrustEvaluator: ServerTrustEvaluating {
    public init() {}

    public func evaluate(_: URLAuthenticationChallenge) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        (.performDefaultHandling, nil)
    }
}
