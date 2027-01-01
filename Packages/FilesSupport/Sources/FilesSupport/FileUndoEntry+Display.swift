import CoreModels
import Localization

extension FileUndoEntry.Kind {
    var actionName: String {
        switch self {
        case .moved: L10n.Browse.actionMove
        case .renamed: L10n.Browse.actionRename
        case .trashed: L10n.Trash.moveToTrash
        case .created, .madeNew: ""
        }
    }
}
