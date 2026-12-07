import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads

public extension SettingsFeature {
    struct VolumeUsage: Equatable, Identifiable, Sendable {
        public let volume: Volume
        public var usage: StorageUsage?

        public var id: String {
            volume.path
        }
    }

    enum AdminPane: Equatable, Sendable, CaseIterable {
        case server, users, thumbnails, accessRules
        case uploads, searchIndex, folderSize, ffmpeg, activity, trash, versions, serverTools
    }
}
