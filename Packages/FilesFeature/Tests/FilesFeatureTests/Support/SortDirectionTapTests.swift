@testable import FilesFeature
@testable import FilesSupport
import Testing

struct SortDirectionTapTests {
    @Test(
        "The open column flips its direction, a new column starts ascending",
        arguments: [
            (SortDirection.ascending, true, SortDirection.descending),
            (.descending, true, .ascending),
            (.ascending, false, .ascending),
            (.descending, false, .ascending),
        ]
    )
    func tapping(direction: SortDirection, isOpenColumn: Bool, expected: SortDirection) {
        #expect(direction.afterTapping(1, current: isOpenColumn ? 1 : 2) == expected)
    }
}
