@testable import DesignSystem
import Testing

struct SortIndicatorTests {
    struct Case: Sendable {
        let indicator: SortIndicator
        let isSorted: Bool
        let hasIcon: Bool
    }

    @Test(
        "Only a sorted column shows a chevron and counts as sorted",
        arguments: [
            Case(indicator: .none, isSorted: false, hasIcon: false),
            Case(indicator: .ascending, isSorted: true, hasIcon: true),
            Case(indicator: .descending, isSorted: true, hasIcon: true),
        ]
    )
    func presentation(_ testCase: Case) {
        #expect(testCase.indicator.isSorted == testCase.isSorted)
        #expect((testCase.indicator.icon != nil) == testCase.hasIcon)
    }

    @Test("A direction flag maps to ascending or descending", arguments: [true, false])
    func initFromDirection(_ isAscending: Bool) {
        #expect(SortIndicator(isAscending: isAscending) == (isAscending ? .ascending : .descending))
    }

    @Test("The cases above cover every indicator")
    func coversEveryCase() {
        #expect(SortIndicator.allCases.count == 3)
    }
}
