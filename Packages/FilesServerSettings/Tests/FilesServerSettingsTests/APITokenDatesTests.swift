@testable import FilesServerSettings
import Foundation
import Testing
import TestUtils

struct APITokenDatesTests {
    private let utc = MockDate.utc
    private let english = MockDate.english

    @Test(arguments: ["2026-11-10T07:00:00.000Z", "2026-11-10T07:00:00Z"])
    func aServerTimestampWithOrWithoutFractionalSecondsIsFormatted(timestamp: String) {
        #expect(APITokenDates.display(timestamp, locale: english, timeZone: utc) == "Nov 10, 2026")
    }

    @Test
    func theDayFollowsTheTimeZone() {
        let tokyo = TimeZone(identifier: "Asia/Tokyo") ?? .gmt
        #expect(APITokenDates.display("2026-11-10T20:00:00.000Z", locale: english, timeZone: tokyo) == "Nov 11, 2026")
    }

    @Test
    func somethingThatIsNotADateIsLeftOut() {
        #expect(APITokenDates.display("", locale: english, timeZone: utc) == nil)
        #expect(APITokenDates.display("yesterday", locale: english, timeZone: utc) == nil)
    }

    @Test
    func aTokenIsExpiredFromTheMomentItsExpiryPasses() {
        let expiry = TestValue.timestampNov10
        let at = ISO8601DateFormatter().date(from: "2026-11-10T07:00:00Z") ?? .distantPast
        #expect(!APITokenDates.isExpired(expiry, now: at.addingTimeInterval(-1)))
        #expect(APITokenDates.isExpired(expiry, now: at))
        #expect(APITokenDates.isExpired(expiry, now: at.addingTimeInterval(1)))
    }

    @Test
    func aTokenThatNeverExpiresOrHasAnUnreadableExpiryIsNotExpired() {
        #expect(!APITokenDates.isExpired(nil, now: .distantFuture))
        #expect(!APITokenDates.isExpired("soon", now: .distantFuture))
    }

    @Test(arguments: [
        (-1.0, APITokenDates.Status.expired),
        (0.0, .expired),
        (1.0, .expiresSoon),
        (7 * 86400.0, .expiresSoon),
        (7 * 86400.0 + 1, .active),
    ])
    func aTokenExpiresSoonInItsLastSevenDays(offset: TimeInterval, expected: APITokenDates.Status) {
        let expiry = ISO8601DateFormatter().date(from: "2026-11-10T07:00:00Z") ?? .distantPast
        #expect(APITokenDates.status(TestValue.timestampNov10, now: expiry.addingTimeInterval(-offset)) == expected)
    }

    @Test
    func aTokenWithoutAReadableExpiryIsActive() {
        #expect(APITokenDates.status(nil, now: .distantFuture) == .active)
        #expect(APITokenDates.status("soon", now: .distantFuture) == .active)
    }
}
