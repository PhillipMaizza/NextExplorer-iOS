@testable import AppStorageKeys
import Foundation
import Testing
import TestUtils

@Suite("Appearance migration")
struct AppearanceMigrationTests {
    struct StoredChoice: Sendable {
        let hasOverride: Bool?
        let isDark: Bool?
        let existing: AppearanceMode?
        let expected: AppearanceMode?
    }

    nonisolated static let storedChoices = [
        StoredChoice(hasOverride: nil, isDark: nil, existing: nil, expected: nil),
        StoredChoice(hasOverride: false, isDark: false, existing: nil, expected: nil),
        StoredChoice(hasOverride: false, isDark: true, existing: nil, expected: nil),
        StoredChoice(hasOverride: true, isDark: false, existing: nil, expected: .light),
        StoredChoice(hasOverride: true, isDark: true, existing: nil, expected: .dark),
        StoredChoice(hasOverride: true, isDark: true, existing: .light, expected: .light),
    ]

    @Test(
        "The two old keys become one mode, never overwrite a mode already chosen, and are removed",
        arguments: storedChoices
    )
    func migrates(_ choice: StoredChoice) throws {
        let suite = TestID.defaultsSuite()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        if let hasOverride = choice.hasOverride {
            defaults.set(hasOverride, forKey: AppStorageKeys.legacyAppearanceOverrideSet)
        }
        if let isDark = choice.isDark {
            defaults.set(isDark, forKey: AppStorageKeys.legacyPrefersDarkMode)
        }
        if let existing = choice.existing {
            defaults.set(existing.rawValue, forKey: AppStorageKeys.appearanceMode)
        }

        AppStorageKeys.migrateAppearance(in: defaults)

        #expect(defaults.string(forKey: AppStorageKeys.appearanceMode) == choice.expected?.rawValue)
        #expect(defaults.object(forKey: AppStorageKeys.legacyAppearanceOverrideSet) == nil)
        #expect(defaults.object(forKey: AppStorageKeys.legacyPrefersDarkMode) == nil)
    }
}
