import Foundation

/// `GET /api/auth/totp`: whether the signed in account asks for a code at sign in, and how many
/// recovery codes it has left (`twoFactorStatus` in `backend/src/services/users/twoFactor.js`).
public struct TwoFactorStatus: Codable, Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case off
        /// A secret was drawn but never confirmed with a code, so the second factor is still off.
        case pending
        case enabled
    }

    let phase: Phase
    let confirmedAt: String?
    public let recoveryCodesLeft: Int

    public var isEnabled: Bool {
        phase == .enabled
    }

    var isPending: Bool {
        phase == .pending
    }

    public init(isEnabled: Bool, isPending: Bool = false, confirmedAt: String? = nil, recoveryCodesLeft: Int = 0) {
        phase = isEnabled ? .enabled : (isPending ? .pending : .off)
        self.confirmedAt = confirmedAt
        self.recoveryCodesLeft = recoveryCodesLeft
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled = "enabled"
        case isPending = "pending"
        case confirmedAt
        case recoveryCodesLeft
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            isEnabled: container.decode(Bool.self, forKey: .isEnabled),
            isPending: container.decode(Bool.self, forKey: .isPending),
            confirmedAt: container.decodeIfPresent(String.self, forKey: .confirmedAt),
            recoveryCodesLeft: container.decode(Int.self, forKey: .recoveryCodesLeft)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(isEnabled, forKey: .isEnabled)
        try container.encode(isPending, forKey: .isPending)
        try container.encodeIfPresent(confirmedAt, forKey: .confirmedAt)
        try container.encode(recoveryCodesLeft, forKey: .recoveryCodesLeft)
    }
}

/// `POST /api/auth/totp/start`: the secret to put in an authenticator app, once, and the
/// `otpauth://` address that carries it (the content of the QR code).
public struct TwoFactorSetup: Codable, Equatable, Sendable {
    public let secret: String
    public let uri: String

    public init(secret: String, uri: String) {
        self.secret = secret
        self.uri = uri
    }

    public var authenticatorURL: URL? {
        URL(string: uri).flatMap { $0.scheme?.lowercased() == "otpauth" ? $0 : nil }
    }
}
