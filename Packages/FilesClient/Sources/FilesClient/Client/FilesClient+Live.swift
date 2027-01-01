import CoreModels
import Dependencies
import Foundation
import NetworkClient

public extension FilesClient {
    static func live(
        networkClient: NetworkClient,
        directoryCacheStore: DirectoryCacheStore = .liveValue,
        textEditorETags: TextEditorETagStore = TextEditorETagStore(),
        now: @escaping @Sendable () -> Date = { Date() },
        activeScope: @escaping @Sendable () -> String = { CacheAccountScope.current }
    ) -> FilesClient {
        let service = FilesService(
            networkClient: networkClient,
            textEditorETags: textEditorETags,
            activeScope: activeScope
        )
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
        client.wireSearch(service)
        client.wireUpdateBranding(service)
        client.wireFolderSizes(service)
        client.wireDownloadVersion(service)
        client.wireThumbnailURL(service)
        client.wireExtractZip(service)
        client.wireFlushDownloadConnections(service)
        client.wireResolveShareLink(service)
        client.wireFetchAPITokens(service)
        client.wireFetchVersionedFiles(service)
        client.wireRestoreTrash(service)
        client.wireDeleteUser(service)
        return client
    }
}

extension FilesClient: DependencyKey {
    public static let testValue = FilesClient()

    public static var liveValue: FilesClient {
        @Dependency(\.networkClient) var networkClient
        @Dependency(\.directoryCacheStore) var directoryCacheStore
        @Dependency(\.textEditorETagStore) var textEditorETags
        return .live(
            networkClient: networkClient,
            directoryCacheStore: directoryCacheStore,
            textEditorETags: textEditorETags
        )
    }
}

public extension DependencyValues {
    var filesClient: FilesClient {
        get { self[FilesClient.self] }
        set { self[FilesClient.self] = newValue }
    }
}
