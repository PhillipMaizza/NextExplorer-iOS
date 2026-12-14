public struct PreviewItemActions {
    var share: (() -> Void)?
    var rename: (() -> Void)?
    var download: (() -> Void)?
    var delete: (() -> Void)?

    public init(
        share: (() -> Void)? = nil,
        rename: (() -> Void)? = nil,
        download: (() -> Void)? = nil,
        delete: (() -> Void)? = nil
    ) {
        self.share = share
        self.rename = rename
        self.download = download
        self.delete = delete
    }
}
