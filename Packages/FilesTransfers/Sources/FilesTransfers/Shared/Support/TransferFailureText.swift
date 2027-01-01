import Localization

public enum TransferFailureText {
    public static func uploads(_ count: Int) -> String {
        count == 1 ? L10n.Uploads.barFailedOne : L10n.Uploads.barFailedMany(count)
    }

    public static func downloads(_ count: Int) -> String {
        count == 1 ? L10n.DownloadQueue.barFailedOne : L10n.DownloadQueue.barFailedMany(count)
    }
}
