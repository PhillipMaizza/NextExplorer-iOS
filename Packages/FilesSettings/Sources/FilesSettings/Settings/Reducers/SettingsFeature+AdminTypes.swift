import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature {
    struct VolumeUsage: Equatable, Identifiable, Sendable {
        let volume: Volume
        var usage: StorageUsage?

        var id: String {
            volume.path
        }
    }
}
