import ComposableArchitecture
import Foundation
import Synchronization

/// Files the app tried to draw a thumbnail of itself (cover art, first lines, a decoded picture) and
/// found nothing in, so a folder of such files is not read again on every scroll. Kept for the session
/// only, and emptied with the decoded thumbnails at every session boundary.
enum ThumbnailMisses {
    private static let keys = LockIsolated(Set<String>())

    static func contains(_ key: String) -> Bool {
        keys.value.contains(key)
    }

    static func insert(_ key: String) {
        keys.withValue { _ = $0.insert(key) }
    }

    static func removeAll() {
        keys.setValue([])
    }
}

/// The first lines of text files already read this session, by file and version.
enum TextSnippetCache {
    private static let shared: Mutex<NSCache<NSString, NSString>> = {
        let cache = NSCache<NSString, NSString>()
        cache.countLimit = 600
        return Mutex(cache)
    }()

    static func snippet(for key: String) -> String? {
        shared.withLock { $0.object(forKey: key as NSString) as String? }
    }

    static func remember(_ snippet: String, for key: String) {
        shared.withLock { $0.setObject(snippet as NSString, forKey: key as NSString) }
    }

    static func removeAll() {
        shared.withLock { $0.removeAllObjects() }
    }
}
