import FilesClient
import FilesSupport
import Testing

struct SearchShortfallTests {
    struct WideningCase: Sendable {
        let shortfall: SearchShortfall?
        let limit: Int
        let wider: Int?
    }

    @Test("Only a full page can be widened, one step at a time, up to the server's own maximum", arguments: [
        WideningCase(shortfall: .firstOnly(count: 1), limit: 100, wider: 300),
        WideningCase(shortfall: .firstOnly(count: 1), limit: 300, wider: 500),
        WideningCase(shortfall: .firstOnly(count: 1), limit: 499, wider: 500),
        WideningCase(shortfall: .firstOnly(count: 1), limit: 500, wider: nil),
        WideningCase(shortfall: .stoppedEarly, limit: 100, wider: nil),
        WideningCase(shortfall: nil, limit: 100, wider: nil),
    ])
    func widerLimit(_ testCase: WideningCase) {
        #expect(testCase.shortfall.widerLimit(than: testCase.limit) == testCase.wider)
    }
}
