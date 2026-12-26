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
    func otherMessagesStayWhole() {
        let message = L10n.Error.rateLimited

        #expect(ErrorMessageParts(message).title == message)
        #expect(ErrorMessageParts(message).advice == nil)
    }
}
