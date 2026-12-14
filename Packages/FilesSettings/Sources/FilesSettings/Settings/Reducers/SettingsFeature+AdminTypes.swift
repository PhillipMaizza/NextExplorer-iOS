import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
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
}
