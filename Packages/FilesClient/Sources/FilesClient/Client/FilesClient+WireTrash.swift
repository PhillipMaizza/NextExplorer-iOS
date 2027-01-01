import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireTrash(_ service: FilesService) {
        fetchTrashZones = { serverURL in
            try await service.fetchTrashZones(serverURL: serverURL)
        }
        verifyTrash = { serverURL in
            try await service.verifyTrash(serverURL: serverURL)
        }
        runTrashMaintenance = { serverURL in
            try await service.runTrashMaintenance(serverURL: serverURL)
        }
        fetchTrash = { serverURL in
            try await service.fetchTrash(serverURL: serverURL)
        }
        fetchTrashEntries = { serverURL, itemID, path in
            try await service.fetchTrashEntries(serverURL: serverURL, itemID: itemID, path: path)
        }
        fetchTrashText = { serverURL, itemID, path in
            try await service.fetchTrashText(serverURL: serverURL, itemID: itemID, path: path)
        }
        restoreTrash = { serverURL, target, destination, shares, onProgress in
            try await service.restoreTrash(
                serverURL: serverURL,
                target: target,
                destination: destination,
                shares: shares,
                onProgress: onProgress
            )
        }
        purgeTrash = { serverURL, ids, forgetUnavailable in
            try await service.purgeTrash(serverURL: serverURL, ids: ids, forgetUnavailable: forgetUnavailable)
        }
        emptyTrash = { serverURL in
            try await service.emptyTrash(serverURL: serverURL)
        }
    }
}
