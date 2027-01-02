@testable import DesignSystem
import Testing

@Suite("EmptyStateView headline and detail")
struct EmptyStateHeadlineTests {
    struct SplitCase {
        let message: String
        let headline: String
        let detail: String?
    }

    @Test(
        "a message splits at its first sentence",
        arguments: [
            SplitCase(
                message: "Can't reach the server. Check your connection and try again.",
                headline: "Can't reach the server",
                detail: "Check your connection and try again."
            ),
            SplitCase(message: "Couldn't open this archive.", headline: "Couldn't open this archive", detail: nil),
            SplitCase(message: "One. Two. Three.", headline: "One", detail: "Two. Three."),
            SplitCase(message: "No trailing space.", headline: "No trailing space", detail: nil),
            SplitCase(message: "削除済みの項目はありません。ここに表示されます。", headline: "削除済みの項目はありません", detail: "ここに表示されます。"),
            SplitCase(message: "", headline: "", detail: nil),
        ]
    )
    func splits(_ split: SplitCase) {
        let parts = EmptyStateView.headlineAndDetail(split.message)
        #expect(parts.headline == split.headline)
        #expect(parts.detail == split.detail)
    }
}
