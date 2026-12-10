import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireFlushDownloadConnections(_ service: FilesService) {
        flushDownloadConnections = { await service.networkClient.flushDownloadConnections() }
        uploadFile = { serverURL, fileURL, fileName, destination, onProgress in
            try await service.uploadFile(
                serverURL: serverURL, fileURL: fileURL, fileName: fileName,
                destination: destination, onProgress: onProgress
            )
        }
        reserveFolderUpload = { serverURL, destination, folderName in
            try await service.reserveFolderUpload(
                serverURL: serverURL, destination: destination, folderName: folderName
            )
        }
        compressItems = { serverURL, items in
            try await service.compressItems(serverURL: serverURL, items: items)
        }
        createShareLink = { serverURL, request in
            try await service.createShareLink(serverURL: serverURL, request: request)
        }
        mySharedLinks = { serverURL in
            try await service.shareLinks(serverURL: serverURL, sharedWithMe: false)
        }
        sharedWithMeLinks = { serverURL in
            try await service.shareLinks(serverURL: serverURL, sharedWithMe: true)
        }
        updateShareLink = { serverURL, shareID, request in
            try await service.updateShareLink(serverURL: serverURL, shareID: shareID, request: request)
        }
        deleteShareLink = { serverURL, shareID in
            try await service.deleteShareLink(serverURL: serverURL, shareID: shareID)
        }
        shareableUsers = { serverURL in
            try await service.shareableUsers(serverURL: serverURL)
        }
    }

    mutating func wireResolveShareLink(_ service: FilesService) {
        resolveShareLink = { serverURL, token in
            try await service.resolveShareLink(serverURL: serverURL, token: token)
        }
        changeOwnPassword = { serverURL, currentPassword, newPassword in
            try await service.changeOwnPassword(
                serverURL: serverURL, currentPassword: currentPassword, newPassword: newPassword
            )
        }
        addOwnPassword = { serverURL, password in
            try await service.addOwnPassword(serverURL: serverURL, password: password)
        }
        fetchAuthMethods = { serverURL in
            try await service.authMethods(serverURL: serverURL)
        }
        fetchAuthStatus = { serverURL in
            try await service.authStatus(serverURL: serverURL)
        }
        fetchTwoFactorStatus = { serverURL in
            try await service.twoFactorStatus(serverURL: serverURL)
        }
        beginTwoFactorSetup = { serverURL in
            try await service.beginTwoFactorSetup(serverURL: serverURL)
        }
        confirmTwoFactorSetup = { serverURL, code in
            try await service.confirmTwoFactorSetup(serverURL: serverURL, code: code)
        }
        replaceRecoveryCodes = { serverURL, password in
            try await service.replaceRecoveryCodes(serverURL: serverURL, password: password)
        }
        disableTwoFactor = { serverURL, password in
            try await service.disableTwoFactor(serverURL: serverURL, password: password)
        }
    }

    mutating func wireFetchAPITokens(_ service: FilesService) {
        fetchAPITokens = { serverURL in
            try await service.apiTokens(serverURL: serverURL)
        }
        createAPIToken = { serverURL, name, scope, expiresInDays, password in
            try await service.createAPIToken(
                serverURL: serverURL,
                name: name,
                scope: scope,
                expiresInDays: expiresInDays,
                password: password
            )
        }
        renameAPIToken = { serverURL, id, name in
            try await service.renameAPIToken(serverURL: serverURL, id: id, name: name)
        }
        revokeAPIToken = { serverURL, id in
            try await service.revokeAPIToken(serverURL: serverURL, id: id)
        }
        serverFeatures = { serverURL in
            try await service.serverFeatures(serverURL: serverURL)
        }
        fetchSystemSettings = { serverURL in
            try await service.fetchSystemSettings(serverURL: serverURL)
        }
        updateThumbnailSettings = { serverURL, settings in
            try await service.updateThumbnailSettings(serverURL: serverURL, settings: settings)
        }
        fetchActivity = { serverURL, filter, before in
            try await service.fetchActivity(serverURL: serverURL, filter: filter, before: before)
        }
        clearActivity = { serverURL in
            try await service.clearActivity(serverURL: serverURL)
        }
    }
}
