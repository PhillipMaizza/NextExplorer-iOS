@testable import FilesServerSettings
import Foundation
import Testing
import TestUtils

@Suite("Settings units")
struct SettingsUnitTests {
    @Test("A unit follows its number and the language, without the number itself", arguments: [
        (SettingsUnit.days, 1, MockDate.english, "day"),
        (.days, 30, MockDate.english, "days"),
        (.hours, 2, Locale(identifier: "de_DE"), "Stunden"),
        (.gigabytes, 1, MockDate.english, "GB"),
    ])
    func text(unit: SettingsUnit, value: Int, locale: Locale, expected: String) {
        #expect(unit.text(for: value, locale: locale) == expected)
    }

    @Test("A title carries its unit in brackets")
    func labelled() {
        #expect(SettingsUnit.minutes
            .labelled(TestFolder.work, locale: MockDate.english) == "\(TestFolder.work) (minutes)")
    }
}
