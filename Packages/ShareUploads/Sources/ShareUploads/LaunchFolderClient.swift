import Dependencies
import DependenciesMacros
import Foundation

@DependencyClient
public struct LaunchFolderClient: Sendable {
    public var load: @Sendable (_ accountID: String) -> String? = { _ in nil }
    public var save: @Sendable (_ accountID: String, _ path: String?) -> Void
    public var retain: @Sendable (_ accountIDs: Set<String>) -> Void
}

extension LaunchFolderClient: DependencyKey {
    static let storageKey = "launchFolders"

    public static var liveValue: LaunchFolderClient {
        live(defaults: .standard)
    }

    static func live(defaults: UserDefaults) -> LaunchFolderClient {
        let store = AccountDefaultsStore<String>(defaults: defaults, key: storageKey)
        return LaunchFolderClient(
            load: { store.read()[$0] },
            save: { accountID, path in store.update { $0[accountID] = path } },
            retain: { accountIDs in store.update { $0 = $0.filter { accountIDs.contains($0.key) } } }
        )
    }

    public static var testValue: LaunchFolderClient {
        inMemory()
    }

    public static func inMemory(_ initial: [String: String] = [:]) -> LaunchFolderClient {
        let values = LockIsolated(initial)
        return LaunchFolderClient(
            load: { values.value[$0] },
            save: { accountID, path in values.withValue { $0[accountID] = path } },
            retain: { accountIDs in values.withValue { $0 = $0.filter { accountIDs.contains($0.key) } } }
        )
    }
}

public extension DependencyValues {
    var launchFolders: LaunchFolderClient {
        get { self[LaunchFolderClient.self] }
        set { self[LaunchFolderClient.self] = newValue }
    }
}
