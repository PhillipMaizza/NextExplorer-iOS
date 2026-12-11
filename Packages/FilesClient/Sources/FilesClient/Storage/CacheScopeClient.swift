import Dependencies
import DependenciesMacros

/// The account scope list and directory caches are read and written under. A feature captures it
/// once when its state is created (the account mount), so a response that arrives after an account
/// switch still lands in the account that asked for it.
@DependencyClient
public struct CacheScopeClient: Sendable {
    public var current: @Sendable () -> String = { "" }
    public var set: @Sendable (_ scope: String) -> Void
    public var markWiped: @Sendable (_ scope: String) -> Void
    public var markEveryAccountWiped: @Sendable () -> Void
}

extension CacheScopeClient: DependencyKey {
    public static let liveValue = CacheScopeClient(
        current: { CacheAccountScope.current },
        set: CacheAccountScope.set,
        markWiped: CacheAccountScope.markWiped,
        markEveryAccountWiped: CacheAccountScope.markEveryAccountWiped
    )

    public static let testValue = CacheScopeClient(
        current: { "" },
        set: { _ in },
        markWiped: { _ in },
        markEveryAccountWiped: {}
    )
    public static let previewValue = testValue
}

public extension DependencyValues {
    var cacheScope: CacheScopeClient {
        get { self[CacheScopeClient.self] }
        set { self[CacheScopeClient.self] = newValue }
    }
}
