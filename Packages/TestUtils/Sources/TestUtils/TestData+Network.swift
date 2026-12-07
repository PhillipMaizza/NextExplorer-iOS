import Foundation

public enum TestHost {
    public static let server = "files.example.com"
    public static let example = "example.com"
    public static let exampleURLString = "https://example.com"
    public static let serverURLString = "https://files.example.com"
    /// The default test server with an explicit port.
    public static let serverWithPort = "files.example.com:8443"
    public static let firstServer = "a.example.com"
    public static let firstServerURLString = "https://a.example.com"
    public static let secondServer = "b.example.com"
    public static let secondServerURLString = "https://b.example.com"
    public static let nextExplorer = "nextexplorer.example.com"
    public static let nextExplorerURLString = "https://nextexplorer.example.com"
    /// A short host used where only the shape of the address matters.
    public static let shortHost = "a.com"
    /// A server address no test signs in to, for cross server checks.
    public static let otherServerURLString = "https://other.example.com"

    public static var serverURL: URL {
        httpsURL(server)
    }

    private static func httpsURL(_ host: String) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        return components.url ?? URL(fileURLWithPath: "/")
    }
}

public enum TestHTTP {
    public static let cookie = "Cookie"
    public static let setCookie = "Set-Cookie"
}

public enum TestETag {
    public static let first = "v1"
    public static let second = "v2"
}

public enum TestCacheKey {
    /// The cache key the favorites list is stored under.
    public static let favorites = "favorites"
}

public enum TestFailure {
    /// The message a simulated transport failure carries.
    public static let offline = "offline"
    public static let serverDown = "Server is down."
    public static let badResponse = "unexpected body"
}
