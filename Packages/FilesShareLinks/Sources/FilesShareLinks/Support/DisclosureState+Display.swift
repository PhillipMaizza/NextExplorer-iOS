import DesignSystem
import Localization

public extension DisclosureState {
    var toggleTitle: String {
        isExpanded ? L10n.Shared.showLess : L10n.Shared.showMore
    }
}
