import NXTFoundation
import Testing

struct ComparableClampedTests {
    @Test(arguments: [
        (value: 0, expected: 1),
        (1, 1),
        (5, 5),
        (10, 10),
        (11, 10),
    ])
    func staysInsideTheRangeIncludingBothEnds(value: Int, expected: Int) {
        #expect(value.clamped(to: 1 ... 10) == expected)
    }
}
