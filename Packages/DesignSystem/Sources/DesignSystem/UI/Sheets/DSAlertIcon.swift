import SwiftUI

public enum DSAlertIcon: Sendable {
    case delete
    case warning
    case failure
    case signOut
    case switchAccount
    case shield
    case drive
    case home
    case unfavorite
    case shareLink
    case restore
    case rename
    case download
    case offline
    case lock
    case camera

    var image: Image {
        switch self {
        case .delete: IconKit.delete
        case .warning: IconKit.warning
        case .failure: IconKit.errorFill
        case .signOut: IconKit.signOut
        case .switchAccount: IconKit.people
        case .shield: IconKit.shield
        case .drive: IconKit.drive
        case .home: IconKit.homeFill
        case .unfavorite: IconKit.unfavorite
        case .shareLink: IconKit.link
        case .restore: IconKit.restore
        case .rename: IconKit.rename
        case .download: IconKit.download
        case .offline: IconKit.availableOffline
        case .lock: IconKit.lock
        case .camera: IconKit.camera
        }
    }
}
