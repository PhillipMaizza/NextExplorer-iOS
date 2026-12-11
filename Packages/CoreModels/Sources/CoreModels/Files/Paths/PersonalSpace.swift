import Localization

/// The account's private folder when the server has personal folders on. The backend reaches it
/// through the logical `personal` path space (`parsePathSpace` in `backend/src/utils/pathUtils.js`)
/// and never lists it among the volumes, so the root screen offers it as its own entry.
public enum PersonalSpace {
    public static let rootPath = "personal"
    public static let receivedSharesRootPath = "share"

    public static func receivedShareRoot(of path: String) -> String? {
        let segments = path.split(separator: "/", omittingEmptySubsequences: true)
        guard segments.count >= 2, segments[0] == receivedSharesRootPath else { return nil }
        return "\(receivedSharesRootPath)/\(segments[1])"
    }

    /// A breadcrumb or title for a path segment: the leading `personal` reads as "My Files".
    public static func displayName(forSegment segment: String, isFirstSegment: Bool) -> String {
        isFirstSegment && segment == rootPath ? L10n.Browse.myFiles : segment
    }

    public static func folderTitle(_ path: String, shareNames: [String: String] = [:]) -> String {
        names(path, shareNames: shareNames).last ?? L10n.Browse.navigationTitle
    }

    public static func trail(_ path: String, shareNames: [String: String] = [:]) -> String {
        PathTrail.text(names(path, shareNames: shareNames).joined(separator: "/"))
    }

    private static func names(_ path: String, shareNames: [String: String]) -> [String] {
        let segments = path.split(separator: "/").map(String.init)
        if let root = receivedShareRoot(of: path) {
            return [L10n.Shared.sharedWithMe] + [shareNames[root]].compactMap(\.self) + segments.dropFirst(2)
        }
        return segments.enumerated().map { index, segment in
            displayName(forSegment: segment, isFirstSegment: index == 0)
        }
    }
}
