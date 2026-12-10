import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireFetchVersionedFiles(_ service: FilesService) {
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
    }

    mutating func wireRestoreTrash(_ service: FilesService) {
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
        updateSystemSettings = { serverURL, patch in
            try await service.updateSystemSettings(serverURL: serverURL, patch: patch)
        }
        updateAccessRules = { serverURL, rules in
            try await service.updateAccessRules(serverURL: serverURL, rules: rules)
        }
        listUsers = { serverURL in
            try await service.listUsers(serverURL: serverURL)
        }
        createUser = { serverURL, request in
            try await service.createUser(serverURL: serverURL, request: request)
        }
        updateUser = { serverURL, userID, request in
            try await service.updateUser(serverURL: serverURL, userID: userID, request: request)
        }
        setUserPassword = { serverURL, userID, newPassword in
            try await service.setUserPassword(serverURL: serverURL, userID: userID, newPassword: newPassword)
        }
    }

    mutating func wireDeleteUser(_ service: FilesService) {
        deleteUser = { serverURL, userID in
            try await service.deleteUser(serverURL: serverURL, userID: userID)
        }
        resetUserSecurity = { serverURL, userID, reset in
            try await service.resetUserSecurity(serverURL: serverURL, userID: userID, reset: reset)
        }
        userVolumes = { serverURL, userID in
            try await service.userVolumes(serverURL: serverURL, userID: userID)
        }
        addUserVolume = { serverURL, userID, request in
            try await service.addUserVolume(serverURL: serverURL, userID: userID, request: request)
        }
        updateUserVolume = { serverURL, userID, volumeID, label, accessMode in
            try await service.updateUserVolume(
                serverURL: serverURL, userID: userID, volumeID: volumeID, label: label, accessMode: accessMode
            )
        }
        removeUserVolume = { serverURL, userID, volumeID in
            try await service.removeUserVolume(serverURL: serverURL, userID: userID, volumeID: volumeID)
        }
        browseAdminDirectories = { serverURL, path in
            try await service.browseAdminDirectories(serverURL: serverURL, path: path)
        }
    }
}
