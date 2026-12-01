import Foundation

public enum TestAccount {
    public static let username = "phillip"
    public static let email = "phillip@example.com"
    public static let fullName = "Phillip Example"
    public static let password = "hunter2"
    /// A six digit authenticator code.
    public static let totpCode = "123456"
    /// A password the server rejects.
    public static let wrongPassword = "wrong"
    public static let rejectedPassword = "nope"
    /// A backup code in the dashed eleven character form.
    public static let recoveryCode = "2HSMP-G9ZSJ"
    /// A six digit code the server rejects.
    public static let invalidTotpCode = "000000"
    /// A base32 authenticator secret.
    public static let totpSecret = "JBSWY3DPEHPK3PXP"
}

public enum TestUser {
    /// First persona of an account pair.
    public static let alice = "alice"
    /// Second persona of an account pair.
    public static let bob = "bob"
    /// A third account name.
    public static let jane = "jane"
    /// The account name the second factor tests sign in with.
    public static let asmith = "asmith"
    /// An account name that differs from the signed in one.
    public static let someoneElse = "someone else"
    /// The signed in account name of the settings and shell tests.
    public static let jdoe = "jdoe"
}

/// Account identifiers in the server address and user name form the app keys its stores by.
public enum TestAccountID {
    public static let alice = "\(TestHost.serverURLString)|\(TestUser.alice)"
    public static let bob = "\(TestHost.serverURLString)|\(TestUser.bob)"
    public static let firstServerAlice = "\(TestHost.firstServerURLString)|\(TestUser.alice)"
    public static let secondServerBob = "\(TestHost.secondServerURLString)|\(TestUser.bob)"
}

public enum TestStorageKey {
    /// A Keychain item key for one stored session.
    public static let session = "session"
    /// The Keychain key all stored sessions live under.
    public static let storedSessions = "storedSessions"
    /// The pre multi account Keychain key for the single active session.
    public static let legacySession = "currentSession"
}

public enum TestSession {
    /// The session cookie name the local auth path uses.
    public static let cookieName = "connect.sid"
    public static let cookieValue = "abc"
    public static let loginCookieValue = "abc123"
    public static let uploadCookieValue = "secret"
    /// A cookie value that replaced the stored one after a relogin.
    public static let refreshedCookieValue = "fresh"
}

public enum TestCertificate {
    public static let subject = "Dev Client"
}

public enum TestAPIToken {
    /// The identifier of the sample API token.
    public static let id = "t1"
    /// The plain text of a freshly issued API token.
    public static let secret = "nxt_abc.def"
}
