import Foundation

public enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String {
        rawValue
    }
}

public extension AppStorageKeys {
    static func migrateAppearance(in defaults: UserDefaults = .standard) {
        defer {
            defaults.removeObject(forKey: legacyAppearanceOverrideSet)
            defaults.removeObject(forKey: legacyPrefersDarkMode)
        }
        guard defaults.object(forKey: appearanceMode) == nil,
              defaults.bool(forKey: legacyAppearanceOverrideSet) else { return }
        let mode: AppearanceMode = defaults.bool(forKey: legacyPrefersDarkMode) ? .dark : .light
        defaults.set(mode.rawValue, forKey: appearanceMode)
    }
}
