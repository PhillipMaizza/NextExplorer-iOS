import NXTFoundation
import Testing

struct StringSentencePerLineTests {
    @Test(arguments: [
        ("", ""),
        ("One sentence.", "One sentence."),
        ("NextExplorer is locked. Open it, then share again.", "NextExplorer is locked.\nOpen it, then share again."),
        ("此服务器需要证书。请打开应用。", "此服务器需要证书。\n请打开应用。"),
    ])
    func breaksAfterEachSentence(input: String, expected: String) {
        #expect(input.sentencePerLine == expected)
    }
}
