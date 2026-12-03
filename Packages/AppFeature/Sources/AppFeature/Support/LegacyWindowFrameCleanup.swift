import Foundation

enum LegacyWindowFrameCleanup {
    private static let legacyPrefixes = [
        "NSWindow Frame SwiftUI.",
        "NSSplitView Subview Frames SwiftUI.",
    ]

    static func run(defaults: UserDefaults = .standard) {
        for key in defaults.dictionaryRepresentation().keys
            where legacyPrefixes.contains(where: key.hasPrefix)
        {
            defaults.removeObject(forKey: key)
        }
    }
}
