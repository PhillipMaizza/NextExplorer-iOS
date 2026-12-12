import CoreModels
import Foundation

public extension FilesClient {
    /// The same `GET /api/preview?path=...` URL `previewFile` downloads, exposed as a plain
    /// synchronous URL for streamable media (video/audio): `AVPlayer` can play it directly,
    /// using the server's existing HTTP Range support for seeking, without buffering the
    /// whole file into memory first the way a full download would.
    static func previewURL(serverURL: URL, item: FileItem) -> URL? {
        try? FilesService.url(serverURL: serverURL, path: APIPath.preview, items: [(QueryKey.path, item.id)])
    }

    /// `GET /api/raw?path=...`: the file served verbatim (`text/plain`, `nosniff`). Handed to
    /// Safari for "Open in Browser": the server has no rendered-HTML endpoint, and cookie auth
    /// means Safari may hit a login page first (or 401 if the server requires auth).
    static func rawFileURL(serverURL: URL, item: FileItem) -> URL? {
        try? FilesService.url(serverURL: serverURL, path: APIPath.raw, items: [(QueryKey.path, item.id)])
    }
}

public extension FilesClient {
    /// The shortest term the app searches. The server's own floor is 3 (`MIN_TERM_LENGTH` in
    /// backend `routes/search.js`); a two character term goes out as `SearchTerm.serverQuery`.
    static let minimumSearchTermLength = 2
    /// How far Show more widens a search, as the web client steps it (`LIMIT_STEPS` in
    /// `SearchResultsView.vue`); the last step is the backend's own `MAX_LIMIT`.
    static let searchLimitSteps = [100, 300, 500]
    /// How long typing waits before a search is sent, as the web client waits
    /// (`useDebounceFn(runSearch, 350)` in `SpotlightSearch.vue`): short enough to feel
    /// immediate, long enough that typing a word is still one request. A tap (scope, retry,
    /// Show more) is a decision already made and never waits.
    static let searchDebounce: Duration = .milliseconds(350)
}

public extension FilesClient {
    func isPersonalSpaceOffered(_ serverURL: URL) async -> Bool {
        await (try? serverFeatures(serverURL))?.isPersonalEnabled == true
    }
}
