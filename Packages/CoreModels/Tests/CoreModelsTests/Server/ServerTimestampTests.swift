@testable import CoreModels
import Foundation
import Testing

struct ServerTimestampTests {
    @Test(arguments: [
        ("2026-11-11T07:00:00.250Z", 1_794_380_400.25),
        ("2026-11-11T07:00:00Z", 1_794_380_400),
    ])
    func readsATimestampWithAndWithoutFractionalSeconds(text: String, seconds: TimeInterval) throws {
        let date = try #require(ServerTimestamp.date(from: text))

        #expect(date.timeIntervalSince1970 == seconds)
    }

    @Test(arguments: ["", "yesterday", "2026-11-11"])
    func anythingElseIsNil(text: String) {
        #expect(ServerTimestamp.date(from: text) == nil)
    }

    @Test
    func writesWhatItReadsBack() throws {
        let text = "2026-11-11T07:00:00.250Z"
        let date = try #require(ServerTimestamp.date(from: text))

        #expect(ServerTimestamp.string(from: date) == text)
    }
}
