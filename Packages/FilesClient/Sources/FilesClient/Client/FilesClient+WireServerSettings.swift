import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireServerSettings(_ service: FilesService) {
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
        updateSystemSettings = { serverURL, patch in
            try await service.updateSystemSettings(serverURL: serverURL, patch: patch)
        }
        updateAccessRules = { serverURL, rules in
            try await service.updateAccessRules(serverURL: serverURL, rules: rules)
        }
        browseAdminDirectories = { serverURL, path in
            try await service.browseAdminDirectories(serverURL: serverURL, path: path)
        }
    }
}
