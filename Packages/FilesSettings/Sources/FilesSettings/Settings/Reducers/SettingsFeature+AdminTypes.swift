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
        var answer: Answer = .waiting

        enum Answer: Equatable {
            case waiting
            case failed
            case measured(StorageUsage)
        }

        var usage: StorageUsage? {
            if case let .measured(usage) = answer { usage } else { nil }
        }

        var id: String {
            volume.path
        }
    }
}
