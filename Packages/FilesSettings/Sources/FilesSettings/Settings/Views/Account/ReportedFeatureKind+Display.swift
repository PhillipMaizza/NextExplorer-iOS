import CoreModels
import DesignSystem
import FilesServerSettings
import Localization
import SwiftUI

extension ReportedFeature.Kind {
    var title: String {
        switch self {
        case .office: L10n.Settings.sectionOnlyOffice
        case .trash: L10n.Settings.serverFeatureTrash
        case .versions: SettingsCategory.versions.title
        case .searchIndex: L10n.SearchIndexSettings.navigationTitle
        }
    }

    var requirement: ServerFeatureRequirement? {
        switch self {
        case .trash: .trash
        case .versions: .fileVersions
        case .office, .searchIndex: nil
        }
    }

    var icon: Image {
        switch self {
        case .office: IconKit.document
        case .trash: IconKit.delete
        case .versions: IconKit.versions
        case .searchIndex: IconKit.search
        }
    }
}
