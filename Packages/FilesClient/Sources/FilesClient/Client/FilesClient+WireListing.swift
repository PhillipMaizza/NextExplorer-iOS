import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireListing(_ service: FilesService) {
        search = { serverURL, path, query, limit in
            try await service.search(serverURL: serverURL, path: path, query: query, limit: limit)
        }
        volumes = { serverURL in
            try await service.volumes(serverURL: serverURL)
        }
        saveFolderSort = { serverURL, path, sort in
            try await service.saveFolderSort(serverURL: serverURL, path: path, sort: sort)
        }
        recentDestinations = { serverURL in
            try await service.recentDestinations(serverURL: serverURL)
        }
        folderSizes = { serverURL, paths in
            try await service.folderSizes(serverURL: serverURL, paths: paths)
        }
        refreshFolderSize = { serverURL, path in
            try await service.refreshFolderSize(serverURL: serverURL, path: path)
        }
        fetchMetadata = { serverURL, path in
            try await service.fetchMetadata(serverURL: serverURL, path: path)
        }
        fetchUsage = { serverURL, path in
            try await service.fetchUsage(serverURL: serverURL, path: path)
        }
        fetchCapabilities = { serverURL in try await service.fetchCapabilities(serverURL: serverURL) }
    }
}
