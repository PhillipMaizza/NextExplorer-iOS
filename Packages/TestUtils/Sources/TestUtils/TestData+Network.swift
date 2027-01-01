import Foundation
import SampleData

public enum TestHost {
    public static let server = SampleServer.filesHost
    public static let example = "example.com"
    public static let exampleURLString = SampleServer.exampleURL.absoluteString
    public static let serverURLString = "https://\(server)"
    public static let serverWithPort = "\(server):8443"
    public static let serverWithPortURLString = "https://\(serverWithPort)"
    public static let firstServer = "a.example.com"
    public static let firstServerURLString = "https://a.example.com"
    public static let secondServer = "b.example.com"
    public static let secondServerURLString = "https://b.example.com"
    public static let nextExplorer = SampleServer.host
    public static let nextExplorerURLString = "https://\(nextExplorer)"
    /// A short host used where only the shape of the address matters.
    public static let shortHost = "a.com"
    public static let nasLocal = "nas.local"
    /// A server address no test signs in to, for cross server checks.
    public static let otherServerURLString = "https://\(SampleServer.otherHost)"

    public static var serverURL: URL {
        httpsURL(server)
    }

    private static func httpsURL(_ host: String) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        return components.url ?? URL(fileURLWithPath: "/")
    }

    public static let localNetworkURL = "http://192.168.1.50:3000"
    public static let office = "https://office.example.com/"
    public static let googleSheet = "https://docs.google.com/spreadsheets/d/ABC/edit"
}

public enum TestHTTP {
    public static let cookie = "Cookie"
    public static let setCookie = "Set-Cookie"
}

public enum TestETag {
    public static let quotedFirst = "\"\(first)\""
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
    public static let down = "down"
    public static let serverDown = "Server is down."
    public static let badResponse = "unexpected body"
    public static let capitalBoom = "Boom"
    public static let excluded = "Excluded."
    public static let lostConnection = "Lost connection"
    public static let nope = "Nope"
    public static let nopeSentence = "Nope."
}

public enum TestMIME {
    public static let ndjson = "application/x-ndjson"
    public static let ndjsonUTF8 = "\(ndjson); charset=utf-8"
}

public enum TestActivity {
    public static let fileDelete = "file.delete"
}

public extension TestValue {
    static let briefcaseIcon = "solid:BriefcaseIcon"
}
