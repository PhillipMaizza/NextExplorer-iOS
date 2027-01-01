import CoreModels
import Localization

extension ServerFeatureRequirement {
    var title: String {
        switch self {
        case .folderSizes: L10n.Settings.serverFeatureFolderSizes
        case .trash: L10n.Settings.serverFeatureTrash
        case .fileVersions: L10n.Settings.serverFeatureVersions
        case .archives: L10n.Settings.serverFeatureArchives
        case .activityLog: L10n.Settings.serverFeatureActivity
        }
    }

    public var neededVersion: String {
        minimumVersion.description
    }
}
