import Localization

public enum SelectionTitle {
    public static func text(count: Int) -> String {
        count == 0 ? L10n.Select.selectItems : L10n.Common.selectedCount(count)
    }

    public static func subtitle(count: Int, of total: Int) -> String {
        L10n.DownloadQueue.bytesOf(count.formatted(), L10n.Shared.itemCount(total))
    }
}
