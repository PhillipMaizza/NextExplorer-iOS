import CoreModels
import Localization

extension AccessRule.Permission {
    var title: String {
        switch self {
        case .readWrite: L10n.AccessRules.permissionReadWrite
        case .readOnly: L10n.AccessRules.permissionReadOnly
        case .hidden: L10n.AccessRules.permissionHidden
        }
    }
}
