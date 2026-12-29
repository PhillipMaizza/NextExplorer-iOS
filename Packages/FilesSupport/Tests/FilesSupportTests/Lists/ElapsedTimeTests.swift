@testable import FilesSupport
import Foundation
import Testing
import TestUtils

struct ElapsedTimeTests {
    @Test(
        "One unit, never less than a minute",
        arguments: [(seconds: 5, count: 1), (740, 12), (10860, 3), (3_888_000, 45)]
    )
    func oneUnit(seconds: Int, count: Int) {
        let now = MockDate.date.addingTimeInterval(TimeInterval(seconds))
        let text = ElapsedTime.text(since: MockDate.date, now: now)

        #expect(text.filter(\.isNumber) == "\(count)")
    }
}
