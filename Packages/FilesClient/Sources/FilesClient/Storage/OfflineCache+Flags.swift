import CoreModels
import Foundation

extension OfflineCache {
    private static func flagURL(_ name: String, create: Bool, scope: String) -> URL? {
        scopeDirectory(create: create, scope: scope)?.appendingPathComponent(name)
    }

    /// A run in progress marker, set when a download starts and cleared on completion, so the next
    /// launch can show a "resuming" state (and auto-sync) after an app kill mid download.
    static func setInterrupted(_ value: Bool) {
        let scope = CacheAccountScope.current
        OfflineManifestState.shared.set(\.isInterrupted, value, scope: scope) {
            writeInterrupted(value, scope: scope)
        }
    }

    private static func writeInterrupted(_ value: Bool, scope: String) {
        guard let url = flagURL(interruptedFileName, create: value, scope: scope) else { return }
        if value {
            try? Data().write(to: url)
            FileProtection.apply(to: url)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }

    static func wasInterrupted() -> Bool {
        let scope = CacheAccountScope.current
        return OfflineManifestState.shared.value(\.isInterrupted, scope: scope) {
            guard let url = flagURL(interruptedFileName, create: false, scope: scope) else { return false }
            return FileManager.default.fileExists(atPath: url.path)
        }
    }

    static func lastAutoSyncAt() -> Date? {
        let scope = CacheAccountScope.current
        return OfflineManifestState.shared.value(\.lastSync, scope: scope) { readLastAutoSyncAt(scope: scope) }
    }

    private static func readLastAutoSyncAt(scope: String) -> Date? {
        guard let url = flagURL(lastSyncFileName, create: false, scope: scope),
              let text = try? String(contentsOf: url, encoding: .utf8),
              let seconds = Double(text)
        else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    static func setLastAutoSyncAt(_ date: Date) {
        let scope = CacheAccountScope.current
        OfflineManifestState.shared.set(\.lastSync, date, scope: scope) { writeLastAutoSyncAt(date, scope: scope) }
    }

    private static func writeLastAutoSyncAt(_ date: Date, scope: String) {
        guard let url = flagURL(lastSyncFileName, create: true, scope: scope) else { return }
        try? String(date.timeIntervalSince1970).write(to: url, atomically: true, encoding: .utf8)
        FileProtection.apply(to: url)
    }
}
