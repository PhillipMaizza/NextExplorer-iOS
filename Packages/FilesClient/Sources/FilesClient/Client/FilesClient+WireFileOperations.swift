import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireFileOperations(_ service: FilesService) {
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
        fetchPermissions = { serverURL, path in
            try await service.fetchPermissions(serverURL: serverURL, path: path)
        }
        changePermissions = { serverURL, path, mode, recursive in
            try await service.changePermissions(serverURL: serverURL, path: path, mode: mode, recursive: recursive)
        }
        changeOwnership = { serverURL, path, owner, group in
            try await service.changeOwnership(serverURL: serverURL, path: path, owner: owner, group: group)
        }
        compressItems = { serverURL, items in
            try await service.compressItems(serverURL: serverURL, items: items)
        }
    }
}
