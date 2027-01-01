import CoreModels
import Localization

package extension PermissionScope {
    var title: String {
        switch self {
        case .owner: L10n.Permissions.scopeOwner
        case .group: L10n.Permissions.scopeGroup
        case .others: L10n.Permissions.scopeOthers
        }
    }
}

package extension PermissionRight {
    var title: String {
        switch self {
        case .read: L10n.Permissions.rightRead
        case .write: L10n.Permissions.rightWrite
        case .execute: L10n.Permissions.rightExecute
        }
    }
}

package extension PermissionScope {
    var macTitle: String {
        switch self {
        case .others: L10n.Permissions.scopeEveryone
        case .owner, .group: title
        }
    }
}

package extension PermissionRight {
    func macTitle(isDirectory: Bool) -> String {
        guard self == .execute else { return title }
        return isDirectory ? L10n.Permissions.rightOpen : L10n.Permissions.rightRun
    }
}
