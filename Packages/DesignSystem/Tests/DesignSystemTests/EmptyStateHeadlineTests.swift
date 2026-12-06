@testable import DesignSystem
import Testing

@Suite("EmptyStateView headline and detail")
struct EmptyStateHeadlineTests {
    @Test(
        "a message splits at its first sentence",
        arguments: [
            (
                "Can't reach the server. Check your connection and try again.",
                "Can't reach the server.",
                "Check your connection and try again."
            ),
            ("Couldn't open this archive.", "Couldn't open this archive.", nil),
            ("One. Two. Three.", "One.", "Two. Three."),
            ("No trailing space.", "No trailing space.", nil),
            ("", "", nil),
        ] as [(String, String, String?)]
    )
    func splits(message: String, headline: String, detail: String?) {
        let parts = EmptyStateView.headlineAndDetail(message)
        #expect(parts.headline == headline)
        #expect(parts.detail == detail)
    }
}
