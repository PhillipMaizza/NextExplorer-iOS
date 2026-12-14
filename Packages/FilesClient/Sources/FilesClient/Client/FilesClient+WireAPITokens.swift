import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireAPITokens(_ service: FilesService) {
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
    }
}
