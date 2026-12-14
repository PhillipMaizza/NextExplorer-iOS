import ClientCertificateFeature
import Foundation
import Localization

public extension ClientCertificateFeature.Status {
    func settingsDetail(now: Date) -> String {
        switch self {
        case .loading: ""
        case .empty: L10n.Settings.clientCertificateNone
        case let .installed(summary):
            switch summary.expiry(now: now) {
            case .valid: summary.subject
            case .expiringSoon: L10n.Settings.clientCertificateExpiresSoon
            case .expired: L10n.Settings.clientCertificateExpired
            }
        }
    }
}
