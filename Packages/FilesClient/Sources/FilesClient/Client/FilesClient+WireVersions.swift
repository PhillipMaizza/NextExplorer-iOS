import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireVersions(_ service: FilesService) {
        fetchVersions = { serverURL, path in
            try await service.fetchVersions(serverURL: serverURL, path: path)
        }
        restoreVersion = { serverURL, path, versionID in
            try await service.restoreVersion(serverURL: serverURL, path: path, versionID: versionID)
        }
        versionText = { serverURL, path, versionID in
            try await service.versionText(serverURL: serverURL, path: path, versionID: versionID)
        }
        deleteVersions = { serverURL, path, ids, all in
            try await service.deleteVersions(serverURL: serverURL, path: path, ids: ids, all: all)
        }
    }
}
