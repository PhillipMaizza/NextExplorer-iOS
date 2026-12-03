import CoreModels
import Localization

extension FileVersion {
    var pinTitle: String {
        isPinned ? L10n.FileInfo.versionUnpin : L10n.FileInfo.versionPin
    }

    var keptBadge: String? {
        isPinned ? L10n.FileInfo.versionKept : nil
    }
}
