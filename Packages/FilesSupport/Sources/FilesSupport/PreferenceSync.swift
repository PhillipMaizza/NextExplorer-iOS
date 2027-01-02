import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

private struct PreferenceSyncID: Hashable {
    let key: UserPreferenceKey
    let scope: String
}

private extension SharedKey where Self == InMemoryKey<[PreferenceSyncID: Bool]>.Default {
    static var lastSavedPreferences: Self {
        Self[.inMemory("lastSavedPreferences"), default: [:]]
    }
}

public extension Shared<UserPreferences> {
    func adoptSaved(_ saved: UserPreferences) {
        @Dependency(\.cacheScope) var cacheScope
        @Shared<[PreferenceSyncID: Bool]>(.lastSavedPreferences) var lastSaved
        let scope = cacheScope.current()
        $lastSaved.withLock { $0 = $0.filter { $0.key.scope != scope } }
        withLock { $0.adopt(saved) }
    }
}

public extension Effect {
    static func syncPreference(
        _ key: UserPreferenceKey,
        _ value: Bool,
        in preferences: Shared<UserPreferences>,
        serverURL: URL?
    ) -> Self {
        guard let serverURL else {
            preferences.withLock { $0[key] = value }
            return .none
        }
        @Dependency(\.cacheScope) var cacheScope
        @Shared(.lastSavedPreferences) var lastSaved
        let id = PreferenceSyncID(key: key, scope: cacheScope.current())
        $lastSaved.withLock { $0[id] = $0[id] ?? preferences.wrappedValue[key] }
        preferences.withLock { $0[key] = value }
        return .run { [cacheScope, $lastSaved] _ in
            @Dependency(\.filesClient) var filesClient
            let result = try await apiResult { try await filesClient.updatePreference(serverURL, key, value) }
            try Task.checkCancellation()
            let saved = $lastSaved.withLock { $0.removeValue(forKey: id) }
            guard case .failure = result, let saved, cacheScope.current() == id.scope else { return }
            preferences.withLock { $0[key] = saved }
        }
        .cancellable(id: id, cancelInFlight: true)
    }
}
