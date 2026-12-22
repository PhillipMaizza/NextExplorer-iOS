@testable import AuthFeature
import Testing

struct LoginHostPlaceholderTests {
    @Test("Very large text gets a shorter example of the same address")
    func shortPlaceholder() {
        let https = LoginFormFeature.URLScheme.https, http = LoginFormFeature.URLScheme.http
        #expect(https.hostPlaceholder(isShort: false).hasSuffix("." + https.hostPlaceholder(isShort: true)))
        #expect(http.hostPlaceholder(isShort: true) == http.hostPlaceholder(isShort: false))
    }
}
