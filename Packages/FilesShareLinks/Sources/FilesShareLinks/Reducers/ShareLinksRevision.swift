public enum ShareLinksRevision {
    /// Bumped by `CreateShareLinkFeature` whenever a link is created, so the Shared tab
    /// reloads without a manual pull to refresh.
    public static let key = "shareLinksRevision"
}
