import AppStorageKeys
@testable import FilesFeature
import SwiftUI
import Testing

struct AppearanceModeTests {
    @Test
    func systemLeavesTheColorSchemeToTheDevice() {
        #expect(AppearanceMode.system.colorScheme == nil)
        #expect(AppearanceMode.light.colorScheme == .light)
        #expect(AppearanceMode.dark.colorScheme == .dark)
    }
}
