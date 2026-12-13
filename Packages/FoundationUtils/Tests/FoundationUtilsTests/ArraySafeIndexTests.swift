import FoundationUtils
import Testing

struct ArraySafeIndexTests {
    @Test(arguments: [
        (index: nil as Int?, expected: nil as String?),
        (-1, nil),
        (0, "a"),
        (2, "c"),
        (3, nil),
    ])
    func readsOnlyIndicesInsideTheArray(index: Int?, expected: String?) {
        #expect(["a", "b", "c"][safe: index] == expected)
    }

    @Test
    func emptyArrayHasNoIndex() {
        #expect([String]()[safe: 0] == nil)
    }
}
