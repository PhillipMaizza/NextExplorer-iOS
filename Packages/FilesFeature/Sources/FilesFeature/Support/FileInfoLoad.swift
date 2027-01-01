import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation

enum FileInfoLoad {
    static func permissionsEffect<Action>(
        path: String,
        serverURL: URL,
        response: @escaping @Sendable (FilePermissions?) -> Action
    ) -> Effect<Action> {
        @Dependency(\.filesClient) var filesClient
        @Dependency(\.continuousClock) var clock
        return .run { send in
            try await clock.sleep(for: InspectorMetrics.followDelay)
            let loaded = try? await filesClient.fetchPermissions(serverURL, path)
            guard !Task.isCancelled else { return }
            await send(response(loaded))
        }
    }

    static func sharedLinksEffect<Action>(
        serverURL: URL,
        response: @escaping @Sendable ([Share]?) -> Action
    ) -> Effect<Action> {
        @Dependency(\.filesClient) var filesClient
        return .run { send in
            let links = try? await filesClient.mySharedLinks(serverURL)
            guard !Task.isCancelled else { return }
            await send(response(links))
        }
    }

    static func links(_ links: [Share]?, at itemID: String) -> [Share]? {
        let path = itemID.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return links?.filter { $0.browsePath == path }
    }

    static func effect<Action>(
        for item: FileItem,
        serverURL: URL,
        settle: Duration? = nil,
        metadata: @escaping @Sendable (Result<FileMetadata, FilesClientError>) -> Action,
        usage: @escaping @Sendable (Result<StorageUsage, FilesClientError>) -> Action
    ) -> Effect<Action> {
        @Dependency(\.filesClient) var filesClient
        @Dependency(\.continuousClock) var clock
        let path = item.id
        let loadMetadata = Effect<Action>.run { send in
            if let settle {
                try await clock.sleep(for: settle)
            }
            try await send(metadata(apiResult { try await filesClient.fetchMetadata(serverURL, path) }))
        }
        guard item.isDirectory, ReceivedShareSpace.shareRoot(of: path) == nil else { return loadMetadata }
        return .merge(loadMetadata, .run { send in
            if let settle {
                try await clock.sleep(for: settle)
            }
            try await send(usage(apiResult { try await filesClient.fetchUsage(serverURL, path) }))
        })
    }
}
