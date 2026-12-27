import CoreModels
import DesignSystem
import Localization
import SwiftUI

public extension ServerFeatureRequirement {
    var title: String {
        switch self {
        case .folderSizes: L10n.Settings.serverFeatureFolderSizes
        case .trash: L10n.Settings.serverFeatureTrash
        case .fileVersions: L10n.Settings.serverFeatureVersions
        case .archives: L10n.Settings.serverFeatureArchives
        case .activityLog: L10n.Settings.serverFeatureActivity
        }
    }

    var icon: Image {
        switch self {
        case .folderSizes: IconKit.folderSize
        case .trash: IconKit.delete
        case .fileVersions: IconKit.versions
        case .archives: IconKit.archiveDocument
        case .activityLog: IconKit.time
        }
    }

    var neededVersion: String {
        minimumVersion.description
    }
}

public extension [ServerFeatureRequirement] {
    var neededVersion: String {
        self.max { $0.minimumVersion < $1.minimumVersion }?.neededVersion ?? ""
    }
}
