import Foundation

public enum CacheLayout {
    /// Under Application Support.
    public static let directoryCacheName = "DirectoryCache"
    public static let listCacheName = "ListCache"
    static let jsonFileExtension = "json"
    /// Thumbnails of files shared into the app, made from the local copy at upload time; in the
    /// App Group container, since the share extension writes them.
    public static let uploadThumbnailsName = "UploadThumbnails"
    /// Under Caches.
    public static let previewCacheName = "PreviewCache"
    /// Per item slot directories inside `previewCacheName`.
    public static let previewNamespaceName = "preview"
    public static let rawDownloadNamespaceName = "download"
    public static let previewSlotNamespaces = [previewNamespaceName, rawDownloadNamespaceName]
    /// Flat directories of account prefixed files inside `previewCacheName`.
    public static let thumbnailsDirectoryName = "thumbnails"
    public static let thumbnailURLsDirectoryName = "thumbnail-urls"
    public static let pdfThumbnailsDirectoryName = "pdf-thumbnails"
    public static let openWithDirectoryName = "open-with"
    public static let flatScopedDirectories = [
        thumbnailsDirectoryName,
        thumbnailURLsDirectoryName,
        pdfThumbnailsDirectoryName,
    ]
    /// Joins the parts of an in memory or hashed cache key (scope, server, path).
    public static let keySeparator = "\n"
    public static let pathTrimCharacters = CharacterSet(charactersIn: "/")

    static func key(_ parts: String...) -> String {
        parts.joined(separator: keySeparator)
    }

    static func keyPrefix(for scope: String) -> String {
        scope + keySeparator
    }
}

public extension CacheAccountScope {
    /// Whether `name` starts with an account prefix (16 hex digits then the separator), as every entry written since
    /// the
    /// caches became account scoped does.
    static func hasAccountPrefix(_ name: String) -> Bool {
        let digits = prefixByteCount * hexDigitsPerByte
        guard name.count > digits,
              name[name.index(name.startIndex, offsetBy: digits)] == prefixSeparator else { return false }
        return name.prefix(digits).allSatisfy(\.isHexDigit)
    }
}
