@testable import FilesServerSettings
import Localization
import SwiftUI
import Testing

@MainActor
struct SettingsNumberFieldTests {
    private func hint(help: String?, defaultValue: Int?) -> String? {
        SettingsNumberField(title: "", help: help, defaultValue: defaultValue, text: .constant("")).hint
    }

    @Test("The limits and the default share one line, and nothing to say leaves no line")
    func limitsAndDefaultShareALine() {
        let usual = L10n.Common.defaultValue("30")
        #expect(hint(help: "1 to 9.", defaultValue: 30) == "1 to 9. \(usual)")
        #expect(hint(help: "1 to 9.", defaultValue: nil) == "1 to 9.")
        #expect(hint(help: nil, defaultValue: 30) == usual)
        #expect(hint(help: nil, defaultValue: nil) == nil)
    }
}
