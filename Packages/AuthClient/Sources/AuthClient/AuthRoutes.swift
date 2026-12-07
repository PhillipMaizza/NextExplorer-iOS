import Foundation
import NetworkClient

/// Auth routes this client talks to, relative to the server base URL. Confirmed against
/// `backend/src/routes/auth.js`.
enum AuthPath {
    static let status = ServerPath.authStatus
    static let branding = ServerPath.branding
    static let login = "api/auth/login"
    static let loginTOTP = "api/auth/login/totp"
    static let me = "api/auth/me"
    static let logout = "api/auth/logout"
    static let oidcMobileLogin = "api/auth/oidc/mobile/login"
    static let oidcExchange = "api/auth/oidc/exchange"
}
