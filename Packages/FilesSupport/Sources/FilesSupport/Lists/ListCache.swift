import FilesClient
import Foundation

/// Whether the list currently on screen came from the server this session (`.live`) or from a
/// saved offline copy (`.cached`, carrying when it was last fetched so the UI can say "5m ago").
/// The Favorites and Shared tabs use this the way `BrowseFeature` uses its own `DataSource`.
public enum CachedListSource: Equatable, Sendable {
    case live
    case cached(fetchedAt: Date)
}

/// Shared "5 minutes ago" formatter for the offline "saved copy" banners, matching the wording
/// `BrowseContentView` already uses.
@MainActor
public enum OfflineRelativeTime {
    private enum Constants {
        static let smallestStep: TimeInterval = 60
    }

    private static let formatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter
    }()

    private static let shortFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    public static func string(from date: Date) -> String {
        formatter.localizedString(for: min(date, .now.addingTimeInterval(-Constants.smallestStep)), relativeTo: .now)
    }

    public static func shortString(from date: Date) -> String {
        shortFormatter.localizedString(for: date, relativeTo: Date())
    }
}

/// Thin typed wrapper over `JSONCacheStore` for the list tabs: encode/decode the Codable payload
/// and build the per server cache key in one place, so Favorites and Shared stay consistent.
public enum ListCache {
    static func key(_ namespace: String, serverURL: URL) -> String {
        "\(namespace)|\(serverURL.absoluteString)"
    }

    public static func load<T: Decodable>(
        _ store: JSONCacheStore, _ namespace: String, serverURL: URL, scope: String, as _: T.Type
    ) -> (value: T, fetchedAt: Date)? {
        guard
            let payload = store.bound(to: scope).read(key: key(namespace, serverURL: serverURL)),
            let value = try? JSONDecoder().decode(T.self, from: payload.data)
        else { return nil }
        return (value, payload.fetchedAt)
    }

    public static func reader<T: Decodable & Sendable>(
        _ store: JSONCacheStore, _ namespace: String, serverURL: URL, scope: String, as type: T.Type
    ) -> @Sendable () -> (value: T, fetchedAt: Date)? {
        { load(store, namespace, serverURL: serverURL, scope: scope, as: type) }
    }

    public static func save(
        _ store: JSONCacheStore,
        _ namespace: String,
        serverURL: URL,
        scope: String,
        value: some Encodable
    ) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        store.bound(to: scope).write(key: key(namespace, serverURL: serverURL), data: data)
    }
}
