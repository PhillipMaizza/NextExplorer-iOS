import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireAccountSecurity(_ service: FilesService) {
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
}
