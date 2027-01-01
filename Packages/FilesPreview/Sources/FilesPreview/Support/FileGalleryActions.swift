import CoreModels

/// The actions the gallery's bars offer on the file on screen, routed back to the caller. `nil`
/// hides a button (no permission, or no editor for the file).
public struct FileGalleryActions {
    public var onShare: ((FileItem) -> Void)?
    public var onRename: ((FileItem) -> Void)?
    public var onDownload: ((FileItem) -> Void)?
    public var offline: ((FileItem) -> PreviewOfflineAction?)?
    public var onDelete: ((FileItem) -> Void)?
    public var onInfo: ((FileItem) -> Void)?
    /// Opens the folder picker; the file leaves the gallery once it has moved.
    public var onMove: ((FileItem) -> Void)?
    /// Stages the file for pasting in another folder, as the list's Copy does.
    public var onCopy: ((FileItem) -> Void)?
    public var onEdit: ((FileItem) -> Void)?

    public init(
        onShare: ((FileItem) -> Void)? = nil,
        onRename: ((FileItem) -> Void)? = nil,
        onDownload: ((FileItem) -> Void)? = nil,
        offline: ((FileItem) -> PreviewOfflineAction?)? = nil,
        onDelete: ((FileItem) -> Void)? = nil,
        onInfo: ((FileItem) -> Void)? = nil,
        onMove: ((FileItem) -> Void)? = nil,
        onCopy: ((FileItem) -> Void)? = nil,
        onEdit: ((FileItem) -> Void)? = nil
    ) {
        self.onShare = onShare
        self.onRename = onRename
        self.onDownload = onDownload
        self.offline = offline
        self.onDelete = onDelete
        self.onInfo = onInfo
        self.onMove = onMove
        self.onCopy = onCopy
        self.onEdit = onEdit
    }
}
