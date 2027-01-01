import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads

public extension AccountSecurityFeature {
    enum PasswordStatus: Equatable, Sendable {
        case unknown
        case present
        case absent
        case unconfirmed
    }

    enum LocalSignInStatus: Equatable, Sendable {
        case unknown
        case enabled
        case disabled
        case unconfirmed
    }
}
