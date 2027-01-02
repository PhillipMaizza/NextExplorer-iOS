import Foundation

public enum TestAccount {
    public static let username = "phillip"
    public static let email = "phillip@example.com"
    public static let fullName = "Phillip Example"
    public static let password = "hunter2"
    public static let totpCode = "123456"
    public static let wrongPassword = "wrong"
    public static let rejectedPassword = "nope"
    public static let invalidTotpCode = "000000"
    public static let validPassword = "secret1"
}

public enum TestUser {
    public static let alice = "alice"
    public static let aliceEmail = "alice@example.com"
    public static let bob = "bob"
    public static let jane = "jane"
    /// The account name the second factor tests sign in with.
    public static let asmith = "asmith"
    /// An account name that differs from the signed in one.
    public static let someoneElse = "someone else"
    /// The signed in account name of the settings and shell tests.
    public static let jdoe = "jdoe"
    public static let adaName = "Ada"
    public static let annaName = "Anna Moreau"
    public static let dupeEmail = "dupe@example.com"
    public static let janeName = "Jane"
    public static let joeEmail = "joe@example.com"
    public static let jonasName = "Jonas Keller"
    public static let demo = "demo"
    public static let root = "root"
    public static let wheelGroup = "wheel"
}

/// Account identifiers in the server address and user name form the app keys its stores by.
public enum TestAccountID {
    public static let alice = "\(TestHost.serverURLString)|\(TestUser.alice)"
    public static let bob = "\(TestHost.serverURLString)|\(TestUser.bob)"
    public static let firstServerAlice = "\(TestHost.firstServerURLString)|\(TestUser.alice)"
    public static let secondServerBob = "\(TestHost.secondServerURLString)|\(TestUser.bob)"
    public static let opaque = "account"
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
    public static let cookieHeader = "\(cookieName)=\(cookieValue)"
    public static let uploadCookieHeader = "\(cookieName)=\(uploadCookieValue)"
    public static let refreshedCookieHeader = "\(cookieName)=\(refreshedCookieValue)"
}

public enum TestCertificate {
    public static let subject = "Dev Client"
}

public enum TestAPIToken {
    public static let id = "t1"
    /// The plain text of a freshly issued API token.
    public static let secret = "nxt_abc.def"
}
