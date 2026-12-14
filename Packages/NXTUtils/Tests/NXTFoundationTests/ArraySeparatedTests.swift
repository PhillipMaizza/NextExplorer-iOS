import NXTFoundation
import Testing

struct ArraySeparatedTests {
    @Test("a divider only stands between two rows", arguments: [
        ("-a", "a"),
        ("a-", "a"),
        ("a--b", "a-b"),
        ("-a-b-", "a-b"),
        ("--", ""),
        ("ab-c", "ab-c"),
    ])
    func dividersOnlyBetweenRows(rows: String, shown: String) {
        #expect(String(Array(rows).separated { $0 == "-" }) == shown)
    }
}
