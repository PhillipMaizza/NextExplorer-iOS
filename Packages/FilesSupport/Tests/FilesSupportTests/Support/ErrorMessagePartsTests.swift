@testable import FilesSupport
import Localization
import Testing

struct ErrorMessagePartsTests {
    @Test(arguments: [
        L10n.Error.offline,
        L10n.Error.timedOut,
        L10n.Settings.accountChangeFailed,
        L10n.Settings.signOutFailed,
        L10n.Settings.switchFailed,
    ])
    func adviceGoesOnItsOwnLine(message: String) {
        let parts = ErrorMessageParts(message)

        #expect(parts.advice?.isEmpty == false)
        #expect([parts.title, parts.advice].compactMap(\.self).joined(separator: " ") == message)
    }

    @Test
    func adviceIsFoundAgainAfterALanguageSwitch() {
        func advice(in language: String) -> String? {
            LocalizationOverride.withLanguage(language) { ErrorMessageParts(L10n.Error.offline).advice }
        }
        let english = advice(in: "en")
        let french = advice(in: "fr")

        #expect(english != nil)
        #expect(french != nil)
        #expect(english != french)
    }

    @Test
    func otherMessagesStayWhole() {
        let message = L10n.Error.rateLimited

        #expect(ErrorMessageParts(message).title == message)
        #expect(ErrorMessageParts(message).advice == nil)
    }
}
