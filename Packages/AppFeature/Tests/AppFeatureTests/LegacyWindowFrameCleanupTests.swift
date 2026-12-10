@testable import AppFeature
import Foundation
import Testing
import TestUtils

@Suite("Legacy window frame cleanup")
struct LegacyWindowFrameCleanupTests {
    private enum Fixture {
        static let legacyKeys = [
            "NSWindow Frame SwiftUI.WindowGroup<SwiftUI.ModifiedContent<AppView, _FrameLayout>>",
            "NSSplitView Subview Frames SwiftUI.WindowGroup<SwiftUI.ModifiedContent<AppView, _FrameLayout>>, Sidebar",
        ]
        static let keptKeys = [
            "NSWindow Frame main-AppWindow-1",
            "NSSplitView Subview Frames main-AppWindow-1, SidebarNavigationSplitView",
            "appLanguage",
        ]
    }

    @Test("Drops the frames saved under a window's type name and keeps every other key")
    func removesOnlyTypeNamedFrames() throws {
        let suite = "legacy-window-frames-\(TestID.name())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for key in Fixture.legacyKeys + Fixture.keptKeys {
            defaults.set("{{0, 0}, {800, 600}}", forKey: key)
        }

        LegacyWindowFrameCleanup.run(defaults: defaults)

        #expect(Fixture.legacyKeys.allSatisfy { defaults.object(forKey: $0) == nil })
        #expect(Fixture.keptKeys.allSatisfy { defaults.object(forKey: $0) != nil })
    }
}
