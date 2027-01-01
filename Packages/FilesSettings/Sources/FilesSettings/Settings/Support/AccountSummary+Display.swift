import CoreModels
import Localization

public extension AccountSummary {
    var adminBadgeValue: String {
        isAdmin ? L10n.UserManagement.badgeAdmin : ""
    }
}
