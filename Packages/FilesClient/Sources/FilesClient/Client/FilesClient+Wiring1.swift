import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireSearch(_ service: FilesService) {
        search = { serverURL, path, query, limit in
            try await service.search(serverURL: serverURL, path: path, query: query, limit: limit)
        }
        favorites = { serverURL in
            try await service.favorites(serverURL: serverURL)
        }
        addFavorite = { serverURL, path in
            try await service.addFavorite(serverURL: serverURL, path: path)
        }
        removeFavorite = { serverURL, path in
            try await service.removeFavorite(serverURL: serverURL, path: path)
        }
        updateFavorite = { serverURL, id, label, icon, color in
            try await service.updateFavorite(serverURL: serverURL, id: id, label: label, icon: icon, color: color)
        }
        reorderFavorites = { serverURL, orderedIDs in
            try await service.reorderFavorites(serverURL: serverURL, orderedIDs: orderedIDs)
        }
        volumes = { serverURL in
            try await service.volumes(serverURL: serverURL)
        }
        fetchPreferences = { serverURL in
            try await service.fetchPreferences(serverURL: serverURL)
        }
        updatePreference = { serverURL, key, value in
            try await service.updatePreference(serverURL: serverURL, key: key, value: value)
        }
        saveFolderSort = { serverURL, path, sort in
            try await service.saveFolderSort(serverURL: serverURL, path: path, sort: sort)
        }
        fetchBranding = { serverURL in
            try await service.fetchBranding(serverURL: serverURL)
        }
    }

    mutating func wireUpdateBranding(_ service: FilesService) {
        updateBranding = { serverURL, appName, appLogoUrl in
            try await service.updateBranding(serverURL: serverURL, appName: appName, appLogoUrl: appLogoUrl)
        }
        uploadServerLogo = { serverURL, jpegData in
            try await service.uploadServerLogo(serverURL: serverURL, jpegData: jpegData)
        }
        renameItem = { serverURL, item, newName in
            try await service.renameItem(serverURL: serverURL, item: item, newName: newName)
        }
        createFolder = { serverURL, path, name in
            try await service.createFolder(serverURL: serverURL, path: path, name: name)
        }
        createFile = { serverURL, path, name in
            try await service.createFile(serverURL: serverURL, path: path, name: name)
        }
        deleteImpact = { serverURL, items in
            try await service.deleteImpact(serverURL: serverURL, items: items)
        }
        deleteItems = { serverURL, items, permanent, onProgress in
            try await service.deleteItems(
                serverURL: serverURL, items: items, permanent: permanent, onProgress: onProgress
            )
        }
        transferItems = { serverURL, items, destination, operation, onProgress in
            try await service.transferItems(
                serverURL: serverURL, items: items, destination: destination, operation: operation,
                onProgress: onProgress
            )
        }
        recentDestinations = { serverURL in
            try await service.recentDestinations(serverURL: serverURL)
        }
    }

    mutating func wireFolderSizes(_ service: FilesService) {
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
        fetchPermissions = { serverURL, path in
            try await service.fetchPermissions(serverURL: serverURL, path: path)
        }
        changePermissions = { serverURL, path, mode, recursive in
            try await service.changePermissions(serverURL: serverURL, path: path, mode: mode, recursive: recursive)
        }
        changeOwnership = { serverURL, path, owner, group in
            try await service.changeOwnership(serverURL: serverURL, path: path, owner: owner, group: group)
        }
        fetchVersions = { serverURL, path in
            try await service.fetchVersions(serverURL: serverURL, path: path)
        }
        restoreVersion = { serverURL, path, versionID in
            try await service.restoreVersion(serverURL: serverURL, path: path, versionID: versionID)
        }
        versionText = { serverURL, path, versionID in
            try await service.versionText(serverURL: serverURL, path: path, versionID: versionID)
        }
    }
}
