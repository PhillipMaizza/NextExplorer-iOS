import CoreModels
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

struct ServerSettingsFormatTests {
    private enum TestValue {
        static let iso = "2026-11-01T07:00:00.000Z"
        static let kilobyte = 1000
        static let purged = 7
    }

    @Test func aTimestampThatIsNotADateGivesNoLine() {
        #expect(ServerSettingsFormat.dateAndTime(iso: "yesterday") == nil)
        #expect(ServerSettingsFormat.dateAndTime(iso: nil) == nil)
    }

    @Test func aServerTimestampReadsAsTheAbbreviatedDateAndTime() throws {
        let date = try #require(ServerTimestamp.date(from: TestValue.iso))
        #expect(ServerSettingsFormat.dateAndTime(iso: TestValue.iso) == date.formatted(
            date: .abbreviated,
            time: .shortened
        ))
    }

    @Test func bytesUseTheFileCountStyle() {
        #expect(ServerSettingsFormat.bytes(TestValue.kilobyte) == "1 KB")
        #expect(ServerSettingsFormat.bytes(.zero) == "0 bytes")
    }

    @Test func aVersionSizeReadsInTheFileCountStyle() {
        let version = FileVersion(
            id: TestFile.aText,
            size: Int64(TestValue.kilobyte),
            modifiedAt: MockDate.date,
            capturedAt: MockDate.date
        )
        #expect(version.sizeLine == "1 KB")
    }

    @Test(arguments: [
        (TrashZone.Reason?.none, L10n.TrashSettings.unavailableMissing),
        (.missing, L10n.TrashSettings.unavailableMissing),
        (.replaced, L10n.TrashSettings.unavailableReplaced),
        (.unreadable, L10n.TrashSettings.unavailableUnreadable),
    ])
    func anUnavailableZoneNamesItsReason(reason: TrashZone.Reason?, line: String) {
        #expect(TrashZone(id: "z", name: "files", isAvailable: false, reason: reason).stateLine == line)
        #expect(TrashZone(id: "z", name: "files", reason: reason).stateLine == L10n.TrashSettings.available)
    }

    @Test func aZoneWithoutBudgetOrPassSaysSo() {
        let zone = TrashZone(id: "z", name: "files")
        #expect(zone.budgetLine == L10n.TrashSettings.noBudget)
        #expect(zone.lastPassLine == L10n.TrashSettings.never)
    }

    @Test func aZoneWithBudgetAndPassFormatsBoth() {
        let zone = TrashZone(
            id: "z",
            name: "files",
            budgetBytes: TestValue.kilobyte,
            lastPass: TrashPass(at: TestValue.iso, purged: TestValue.purged)
        )
        #expect(zone.budgetLine == "1 KB")
        #expect(zone.lastPassLine == L10n.TrashSettings.lastPassPurged(
            ServerSettingsFormat.dateAndTime(iso: TestValue.iso) ?? "",
            TestValue.purged
        ))
    }

    @Test func aPassWithAnUnreadableTimeFallsBackToNever() {
        let zone = TrashZone(id: "z", name: "files", lastPass: TrashPass(at: "soon", purged: TestValue.purged))
        #expect(zone.lastPassLine == L10n.TrashSettings.lastPassPurged(L10n.TrashSettings.never, TestValue.purged))
    }

    @Test func anEventWithoutATimestampHasNoTimeLine() {
        #expect(ActivityEvent(id: "e1", at: "never", action: "login").timeLine == nil)
    }

    @Test func anEventTimeLineIsItsTimeAsTheGroupNamesTheDay() throws {
        let event = ActivityEvent(id: "e1", at: TestValue.iso, action: "login")
        let date = try #require(event.date)
        #expect(event.timeLine == date.formatted(date: .omitted, time: .shortened))
    }
}
