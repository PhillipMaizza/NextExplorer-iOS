import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireFavorites(_ service: FilesService) {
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
    }
}
