import Foundation

public extension AdminSettingsFeature {
    enum AdminPane: Equatable, Sendable, CaseIterable {
        case server, users, thumbnails, accessRules
        case uploads, searchIndex, folderSize, ffmpeg, activity, trash, versions, serverTools
    }
}
