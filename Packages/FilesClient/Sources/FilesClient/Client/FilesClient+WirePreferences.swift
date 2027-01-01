import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wirePreferences(_ service: FilesService) {
        fetchPreferences = { serverURL in
            try await service.fetchPreferences(serverURL: serverURL)
        }
        updatePreference = { serverURL, key, value in
            try await service.updatePreference(serverURL: serverURL, key: key, value: value)
        }
        fetchBranding = { serverURL in
            try await service.fetchBranding(serverURL: serverURL)
        }
        updateBranding = { serverURL, appName, appLogoUrl in
            try await service.updateBranding(serverURL: serverURL, appName: appName, appLogoUrl: appLogoUrl)
        }
        uploadServerLogo = { serverURL, jpegData in
            try await service.uploadServerLogo(serverURL: serverURL, jpegData: jpegData)
        }
    }
}
