import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireVersionedFiles(_ service: FilesService) {
        fetchVersionedFiles = { serverURL, filter, offset, limit in
            try await service.fetchVersionedFiles(
                serverURL: serverURL,
                filter: filter,
                offset: offset,
                limit: limit
            )
        }
        fetchVersionedFile = { serverURL, id in
            try await service.fetchVersionedFile(serverURL: serverURL, id: id)
        }
        deleteVersionsOfFile = { serverURL, id, ids in
            try await service.deleteVersionsOfFile(serverURL: serverURL, id: id, ids: ids)
        }
    }
}
