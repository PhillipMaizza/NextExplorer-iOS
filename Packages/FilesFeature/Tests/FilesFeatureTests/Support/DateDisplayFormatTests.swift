@testable import FilesFeature
@testable import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

struct DateDisplayFormatTests {
    /// Noon UTC the day after `MockDate.date` (2023-11-15T12:00:00Z), not midnight: keeps the calendar day
    /// stable across any reasonable local time zone the test machine might run in.
    private let date = MockDate.date.addingTimeInterval(49_600)

    @Test
    func slashMonthDayYearFormatsAsSlashSeparatedUSOrder() {
        #expect(DateDisplayFormat.slashMonthDayYear.string(from: date) == "11/15/2023")
    }

    @Test
    func slashDayMonthYearFormatsAsSlashSeparatedInternationalOrder() {
        #expect(DateDisplayFormat.slashDayMonthYear.string(from: date) == "15/11/2023")
    }

    @Test
    func dashYearMonthDayFormatsAsISO8601DateOnly() {
        #expect(DateDisplayFormat.dashYearMonthDay.string(from: date) == "2023-11-15")
    }

    @Test
    func dashDayMonthYearFormatsAsDashSeparatedInternationalOrder() {
        #expect(DateDisplayFormat.dashDayMonthYear.string(from: date) == "15-11-2023")
    }

    @Test
    func dashMonthDayYearFormatsAsDashSeparatedUSOrder() {
        #expect(DateDisplayFormat.dashMonthDayYear.string(from: date) == "11-15-2023")
    }

    @Test
    func dotDayMonthYearFormatsAsDotSeparatedInternationalOrder() {
        #expect(DateDisplayFormat.dotDayMonthYear.string(from: date) == "15.11.2023")
    }

    @Test
    func abbreviatedMonthDayYearFormatsWithAShortMonthName() {
        #expect(DateDisplayFormat.abbreviatedMonthDayYear.string(from: date) == "Nov 15, 2023")
    }

    @Test
    func dayAbbreviatedMonthYearFormatsWithTheDayFirst() {
        #expect(DateDisplayFormat.dayAbbreviatedMonthYear.string(from: date) == "15 Nov 2023")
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
