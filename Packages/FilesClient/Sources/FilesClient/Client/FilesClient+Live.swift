import CoreModels
import Dependencies
import Foundation
import NetworkClient

public extension FilesClient {
    static func live(
        networkClient: NetworkClient,
        directoryCacheStore: DirectoryCacheStore = .liveValue,
        now: @escaping @Sendable () -> Date = { Date() },
        activeScope: @escaping @Sendable () -> String = { CacheAccountScope.current }
    ) -> FilesClient {
        let service = FilesService(networkClient: networkClient, activeScope: activeScope)
        let resolver = BrowseResolver(
            service: service, directoryCacheStore: directoryCacheStore, now: now, activeScope: activeScope
        )
        var client = FilesClient()
        client.browse = { serverURL, path in
            try await resolver.browse(serverURL: serverURL, path: path, isLowPriority: false)
        }
        client.prefetchDirectory = { serverURL, path in
            _ = try? await resolver.browse(serverURL: serverURL, path: path, isLowPriority: true)
        }
        client.wireListing(service)
        client.wireFavorites(service)
        client.wirePreferences(service)
        client.wireFileOperations(service)
        client.wireVersions(service)
        client.wireVersionEdits(service)
        client.wireVersionedFiles(service)
        client.wirePreview(service)
        client.wireDownloads(service)
        client.wireUploads(service)
        client.wireShares(service)
        client.wireAccountSecurity(service)
        client.wireAPITokens(service)
        client.wireServerSettings(service)
        client.wireUsers(service)
        client.wireTrash(service)
        return client
    }
}

extension FilesClient: DependencyKey {
    public static let testValue = FilesClient()

    public static var liveValue: FilesClient {
        @Dependency(\.networkClient) var networkClient
        @Dependency(\.directoryCacheStore) var directoryCacheStore
        return .live(networkClient: networkClient, directoryCacheStore: directoryCacheStore)
    }
}

public extension DependencyValues {
    var filesClient: FilesClient {
        get { self[FilesClient.self] }
        set { self[FilesClient.self] = newValue }
    }
}
