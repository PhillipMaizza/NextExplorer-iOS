@testable import DesignSystem
import Testing

struct ToastSentencesTests {
    @Test(
        "The first sentence is the title without its full stop, the others are the detail",
        arguments: [
            ("Couldn’t save", "Couldn’t save", String?.none),
            ("Couldn’t save.", "Couldn’t save", nil),
            ("Couldn’t save. Try again.", "Couldn’t save", "Try again."),
            ("Loading...", "Loading...", nil),
            ("保存できません。もう一度お試しください。", "保存できません", "もう一度お試しください。"),
        ]
    )
    func split(text: String, title: String, detail: String?) {
        let sentences = ToastSentences(text)

        #expect(sentences.title == title)
        #expect(sentences.detail == detail)
    }
}
