@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct ServerTimestampTests {
    @Test(arguments: [
        ("2026-11-11T07:00:00.250Z", 1_794_380_400.25),
        ("2026-11-11T07:00:00Z", 1_794_380_400),
        ("2026-11-11T09:00:00+02:00", 1_794_380_400),
        ("2026-11-11T09:00:00.250+0200", 1_794_380_400.25),
        ("2026-11-11T07:00:00.250999Z", 1_794_380_400.25),
        (" 2026-11-11T07:00:00Z", 1_794_380_400),
    ])
    func readsEverySpellingOfATimestamp(text: String, seconds: TimeInterval) throws {
        let date = try #require(ServerTimestamp.date(from: text))

        #expect(date.timeIntervalSince1970 == seconds)
    }

    @Test(arguments: ["", "yesterday", "2026-11-11", "2026-11-11T07:00:60Z"])
    func anythingElseIsNil(text: String) {
        #expect(ServerTimestamp.date(from: text) == nil)
    }

    @Test
    func writesWhatItReadsBack() throws {
        let text = "2026-11-11T07:00:00.250Z"
        let date = try #require(ServerTimestamp.date(from: text))

        #expect(ServerTimestamp.string(from: date) == text)
    }

    @Test("A date keeps the exact value cached files are signed with", arguments: [
        ISO8601DateFormatter.Options.withInternetDateTime,
        [.withInternetDateTime, .withFractionalSeconds],
    ])
    func readsTheSameValueAsTheSystemFormatter(options: ISO8601DateFormatter.Options) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = options

        let texts = (-100 ..< 400).map {
            formatter.string(from: MockDate.date.addingTimeInterval(Double($0) * 7_654_321.987))
        }

        #expect(texts.map(ServerTimestamp.date(from:)) == texts.map(formatter.date(from:)))
    }
}
