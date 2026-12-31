import Foundation
import NetworkClient
import Testing

@Suite("Redirects of a request with a hand set cookie")
struct HandSetCookieRedirectTests {
    @Test(arguments: [
        ("https://files.test/a", "https://files.test/b", true),
        ("http://files.test/a", "https://files.test/a", true),
        ("https://Files.test/a", "HTTPS://files.test/b", true),
        ("https://files.test/a", "http://files.test/a", false),
        ("https://files.test/a", "https://login.test/a", false),
        ("https://files.test/a", "https://files.test.evil.test/a", false),
    ])
    func followsOnlyOnTheSameHostAndNeverToPlainHTTP(source: String, target: String, isFollowed: Bool) throws {
        let original = try URLRequest(url: #require(URL(string: source)))
        let redirected = try URLRequest(url: #require(URL(string: target)))
        #expect((HandSetCookieRedirect.allowed(redirected, after: original) != nil) == isFollowed)
    }
}
