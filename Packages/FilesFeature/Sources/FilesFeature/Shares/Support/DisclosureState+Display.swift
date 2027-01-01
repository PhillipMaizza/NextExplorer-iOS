import DesignSystem
import Localization

extension DisclosureState {
    var toggleTitle: String {
        isExpanded ? L10n.Shared.showLess : L10n.Shared.showMore
    }
}
