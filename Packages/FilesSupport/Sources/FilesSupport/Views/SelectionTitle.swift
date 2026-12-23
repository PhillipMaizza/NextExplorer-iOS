import Localization

public enum SelectionTitle {
    public static func text(count: Int) -> String {
        count == 0 ? L10n.Select.selectItems : L10n.Common.selectedCount(count)
    }
}
