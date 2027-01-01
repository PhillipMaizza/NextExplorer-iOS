import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

struct DateDisplayFormatTests {
    /// Noon UTC the day after `MockDate.date` (2023-11-15T12:00:00Z), not midnight: keeps the calendar day
    /// stable across any reasonable local time zone the test machine might run in.
    private let date = MockDate.date.addingTimeInterval(49_600)

    @Test("each format writes the date in its own order and separator", arguments: [
        (DateDisplayFormat.slashMonthDayYear, "11/15/2023"),
        (.slashDayMonthYear, "15/11/2023"),
        (.dashYearMonthDay, "2023-11-15"),
        (.dashDayMonthYear, "15-11-2023"),
        (.dashMonthDayYear, "11-15-2023"),
        (.dotDayMonthYear, "15.11.2023"),
        (.abbreviatedMonthDayYear, "Nov 15, 2023"),
        (.dayAbbreviatedMonthYear, "15 Nov 2023"),
    ])
    func formats(format: DateDisplayFormat, expected: String) {
        #expect(format.string(from: date) == expected)
    }

    @Test
    func includeTimeAppendsATimeSuffixAfterTheDate() {
        let dateOnly = DateDisplayFormat.dashYearMonthDay.string(from: date)
        let withTime = DateDisplayFormat.dashYearMonthDay.string(from: date, includeTime: true)
        let suffix = withTime.dropFirst(dateOnly.count)
        #expect(withTime.hasPrefix(dateOnly))
        #expect(suffix.hasPrefix(", "))
        #expect(suffix.dropFirst(2).contains { $0.isNumber })
    }

    @Test
    func tableStringShowsTheDateAloneBeforeYesterday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let format = DateDisplayFormat.dashYearMonthDay
        #expect(format
            .tableString(from: date, now: date.addingTimeInterval(2 * 86_400), calendar: calendar) == "2023-11-15")
    }

    @Test
    func tableStringNamesTodayAndYesterdayWithTheTime() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let format = DateDisplayFormat.dashYearMonthDay
        let today = format.tableString(from: date, now: date, calendar: calendar)
        let yesterday = format.tableString(from: date, now: date.addingTimeInterval(86_400), calendar: calendar)
        #expect(today.hasPrefix("\(L10n.Browse.today), "))
        #expect(yesterday.hasPrefix("\(L10n.Browse.yesterday), "))
    }
}
