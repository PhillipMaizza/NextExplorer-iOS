import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireVersionEdits(_ service: FilesService) {
        downloadVersion = { serverURL, path, versionID, destination in
            try await service.downloadVersion(
                serverURL: serverURL,
                path: path,
                versionID: versionID,
                to: destination
            )
        }
        copyVersion = { serverURL, path, versionID, destination in
            try await service.copyVersion(
                serverURL: serverURL,
                path: path,
                versionID: versionID,
                destination: destination
            )
        }
        replaceWithVersion = { serverURL, path, versionID, target in
            try await service.replaceWithVersion(
                serverURL: serverURL, path: path, versionID: versionID, target: target
            )
        }
        updateVersion = { serverURL, path, versionID, label, pinned in
            try await service.updateVersion(
                serverURL: serverURL,
                path: path,
                versionID: versionID,
                label: label,
                pinned: pinned
            )
        }
    }
}
