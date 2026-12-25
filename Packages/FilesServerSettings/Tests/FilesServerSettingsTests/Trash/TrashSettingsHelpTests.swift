@testable import FilesServerSettings
import Localization
import Testing

struct TrashSettingsHelpTests {
    @Test("The limits and the default share the line below the title")
    func limitsAndDefaultShareALine() {
        let usual = L10n.Common.defaultValue("30")
        #expect(TrashSettingsHelp.entry("Days", "1 to 9.", defaultValue: 30) == "Days\n1 to 9. \(usual)")
        #expect(TrashSettingsHelp.entry("Days", "1 to 9.") == "Days\n1 to 9.")
        #expect(TrashSettingsHelp.entry("Days", defaultValue: 30) == "Days\n\(usual)")
    }
}
