import CoreModels
import Localization

extension FolderSizeMode {
    var title: String {
        switch self {
        case .off: L10n.FolderSizeSettings.modeOff
        case .shallow: L10n.FolderSizeSettings.modeShallow
        case .full: L10n.FolderSizeSettings.modeFull
        }
    }
}
