@testable import FilesServerSettings
import Foundation
import Testing
import TestUtils

@Suite("Settings units")
struct SettingsUnitTests {
    @Test("A unit follows its number and the language, without the number itself", arguments: [
        (SettingsUnit.days, 1, MockDate.english, "day"),
        (.days, 30, MockDate.english, "days"),
        (.days, 3650, MockDate.english, "days"),
        (.days, 3650, Locale(identifier: "fr_FR"), "jours"),
        (.days, 30, Locale(identifier: "he"), "ימ׳"),
        (.hours, 2, Locale(identifier: "de_DE"), "Stunden"),
        (.megabytes, 8, MockDate.english, "MB"),
        (.gigabytes, 1, MockDate.english, "GB"),
    ])
    func text(unit: SettingsUnit, value: Int, locale: Locale, expected: String) {
        #expect(unit.text(for: value, locale: locale) == expected)
    }

    @Test("Limits name both ends, with the unit once", arguments: [
        (1 ... 720, SettingsUnit.hours as SettingsUnit?, "1 to 720 hours"),
        (1 ... 3650, .days, "1 to 3650 days"),
        (1 ... 1000, nil, "1 to 1000"),
    ])
    func limits(range: ClosedRange<Int>, unit: SettingsUnit?, expected: String) {
        #expect(SettingsUnit.limits(range, unit, locale: MockDate.english) == expected)
    }

    @Test("A title carries its unit in brackets")
    func labelled() {
        #expect(SettingsUnit.minutes
            .labelled(TestFolder.work, locale: MockDate.english) == "\(TestFolder.work) (minutes)")
    }
}
