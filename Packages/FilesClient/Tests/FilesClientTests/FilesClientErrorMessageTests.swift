@testable import FilesClient
import Localization
import Testing
import TestUtils

struct FilesClientErrorMessageTests {
    @Test("Each error is told in its own words, and a message from the server is shown as it came", arguments: [
        (FilesClientError.sessionExpired, L10n.Error.sessionExpired),
        (.forbidden(message: nil), L10n.Error.forbidden),
        (.forbidden(message: TestFailure.offline), TestFailure.offline),
        (.rateLimited, L10n.Error.rateLimited),
        (.network(TestFailure.offline), L10n.Error.network),
        (.offline, L10n.Error.offline),
        (.timedOut, L10n.Error.timedOut),
        (.changedOnServer, L10n.Error.changedOnServer),
        (.decoding(TestFailure.offline), L10n.Error.decoding),
        (.server(statusCode: 500), L10n.Error.server(500)),
        (.serverMessage(statusCode: 404, message: TestFailure.offline), TestFailure.offline),
        (.clientCertificateRequired, L10n.Error.clientCertificateRequired),
        (.clientCertificateRejected, L10n.Error.clientCertificateRejected),
        (.serverCertificateNotTrusted, L10n.Error.serverCertificateNotTrusted),
        (.serverCertificateChanged, L10n.Error.serverCertificateChanged),
        (.archivePasswordRequired, L10n.Browse.archivePasswordMessage),
        (.archiveInvalidPassword, L10n.Browse.archivePasswordInvalid),
    ])
    func userMessage(error: FilesClientError, expected: String) {
        #expect(error.userMessage == expected)
    }

    @Test("A titled message puts the title on its own line above the reason")
    func titledMessage() {
        #expect(FilesClientError.offline.message(titled: TestValue.report)
            == "\(TestValue.report)\n\(L10n.Error.offline)")
    }
}
