import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireShares(_ service: FilesService) {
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
        resolveShareLink = { serverURL, token in
            try await service.resolveShareLink(serverURL: serverURL, token: token)
        }
    }
}
