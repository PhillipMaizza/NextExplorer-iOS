import DesignSystem
import Localization
import SwiftUI

extension ReportedFeature.Kind {
    var title: String {
        switch self {
        case .office: L10n.Settings.sectionOnlyOffice
        case .trash: SettingsCategory.trash.title
        case .versions: SettingsCategory.versions.title
        case .searchIndex: L10n.SearchIndexSettings.navigationTitle
        }
    }

    var icon: Image {
        switch self {
        case .office: IconKit.document
        case .trash: IconKit.delete
        case .versions: IconKit.archiveDocument
        case .searchIndex: IconKit.search
        }
    }
}
