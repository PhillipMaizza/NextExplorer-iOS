import SwiftUI

public enum DSAlertIcon: Sendable {
    case delete
    case warning
    case signOut
    case shield
    case drive
    case unfavorite
    case shareLink
    case restore
    case rename
    case download
    case offline
    case lock
    case camera

    public var image: Image {
        switch self {
        case .delete: IconKit.delete
        case .warning: IconKit.warning
        case .signOut: IconKit.signOut
        case .shield: IconKit.shield
        case .drive: IconKit.drive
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
