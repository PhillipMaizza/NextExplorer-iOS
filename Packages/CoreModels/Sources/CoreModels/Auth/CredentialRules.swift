import Foundation
import NXTFoundation

public enum CredentialRules {
    /// The backend rejects anything shorter with `VALIDATION_PASSWORD_TOO_SHORT`.
    public static let minimumPasswordLength = 6

    /// The length of an authenticator app code, which the six boxes and the auto submit follow.
    public static let authenticatorCodeLength = 6

    private static let asciiDigits: Set<Character> = Set("0123456789")

    public static func authenticatorCode(_ text: String) -> String {
        String(text.filter { asciiDigits.contains($0) }.prefix(authenticatorCodeLength))
    }

    /// An `x@y` shape, as the web form's email field accepts; the server only needs one.
    public static func isEmailShaped(_ text: String) -> Bool {
        let trimmed = text.trimmed
        return trimmed.range(of: #"^[^\s@]+@[^\s@]+$"#, options: .regularExpression) != nil
    }

    public static func isPasswordLongEnough(_ text: String) -> Bool {
        text.utf16.count >= minimumPasswordLength
    }

    public static func usernameKey(_ username: String) -> String {
        String(String.UnicodeScalarView(username.trimmed.unicodeScalars.map {
            ("A" ... "Z").contains($0) ? Unicode.Scalar($0.value + 32) ?? $0 : $0
        }))
    }

    public static func emailKey(_ email: String) -> String {
        email.trimmed.lowercased()
    }
}
