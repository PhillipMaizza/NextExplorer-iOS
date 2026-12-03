import CoreModels
import Localization

extension AccountSummary {
    var adminBadgeValue: String {
        isAdmin ? L10n.UserManagement.badgeAdmin : ""
    }
}
