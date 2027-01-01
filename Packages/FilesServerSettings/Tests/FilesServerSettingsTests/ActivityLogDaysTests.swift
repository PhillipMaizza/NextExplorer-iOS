import CoreModels
@testable import FilesServerSettings
import Foundation
import Testing
import TestUtils

@Suite("Activity log days")
struct ActivityLogDaysTests {
    private static let midnight = Calendar.current.startOfDay(for: MockDate.date)

    private func event(_ id: String, at date: Date?) -> ActivityEvent {
        ActivityEvent(id: id, at: date.map(ServerTimestamp.string(from:)) ?? "", action: "sign-in")
    }

    @Test("Events of one day share a section across pages, the newest day first and undated events last")
    func daysAcrossPages() {
        var state = ActivityLogFeature.State(serverURL: TestHost.serverURL)
        state.events = [
            event("late", at: Self.midnight.addingTimeInterval(.hour)),
            event("midnight", at: Self.midnight),
            event("undated", at: nil),
        ]
        state.events += [
            event("evening", at: Self.midnight.addingTimeInterval(-1)),
            event("noon", at: Self.midnight.addingTimeInterval(-12 * .hour)),
        ]

        let days = state.eventDays

        #expect(days.map { $0.events.map(\.id) } == [["late", "midnight"], ["evening", "noon"], ["undated"]])
        #expect(days.first?.day == Self.midnight)
        #expect(days.last?.title == nil)
    }
}
