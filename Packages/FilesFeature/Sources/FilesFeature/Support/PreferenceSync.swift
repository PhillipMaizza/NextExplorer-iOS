import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation

private enum PreferenceSyncID: Hashable {
    case key(UserPreferenceKey)
}

extension Effect {
    static func syncPreference(
        _ key: UserPreferenceKey,
        _ value: Bool,
        in preferences: Shared<UserPreferences>,
        serverURL: URL?
    ) -> Self {
        preferences.withLock { $0[key] = value }
        guard let serverURL else { return .none }
        return .run { _ in
            @Dependency(\.filesClient) var filesClient
            _ = try await apiResult { try await filesClient.updatePreference(serverURL, key, value) }
        }
        .cancellable(id: PreferenceSyncID.key(key), cancelInFlight: true)
    }
}
