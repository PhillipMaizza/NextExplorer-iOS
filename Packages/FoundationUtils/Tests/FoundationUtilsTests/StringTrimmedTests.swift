import FoundationUtils
import Testing

struct StringTrimmedTests {
    @Test(arguments: [
        ("", ""),
        ("   ", ""),
        ("abc", "abc"),
        ("  abc\n\t", "abc"),
        (" a b ", "a b"),
        ("\n  ünï cödé  \n", "ünï cödé"),
    ])
    func dropsOuterWhitespaceAndNewlinesOnly(input: String, expected: String) {
        #expect(input.trimmed == expected)
    }
}
