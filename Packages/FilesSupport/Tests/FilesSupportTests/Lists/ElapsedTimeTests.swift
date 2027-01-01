@testable import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

struct ElapsedTimeTests {
    @Test(
        "One unit, never less than a minute",
        arguments: [
            (seconds: 5, text: "1 min. ago"),
            (740, "12 min. ago"),
            (10860, "3 hr. ago"),
            (3_888_000, "45 days ago"),
        ]
    )
    func oneUnit(seconds: Int, text: String) {
        let now = MockDate.date.addingTimeInterval(TimeInterval(seconds))
        let shown = LocalizationOverride.withLanguage("en") {
            ElapsedTime.text(since: MockDate.date, now: now)
        }

        #expect(shown == text)
    }
}
