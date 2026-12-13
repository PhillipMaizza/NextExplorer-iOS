import FilesArchiveReader
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing

struct ArchiveFailureMappingTests {
    @Test("An archive problem is worded for the user, whatever raised it", arguments: [
        (ArchiveBrowserFeature.Failure(message: "kept") as any Error, "kept"),
        (ArchiveReaderError.entryTooLarge, L10n.Archive.entryTooLarge),
        (ArchiveReaderError.unsupportedFormat, L10n.Archive.unreadable),
        (ArchiveReaderError.entryNotFound, L10n.Archive.unreadable),
        (FilesClientError.server(statusCode: 409), L10n.Archive.passwordProtected),
        (FilesClientError.serverMessage(statusCode: 409, message: "x"), L10n.Archive.passwordProtected),
        (FilesClientError.server(statusCode: 413), L10n.Archive.tooManyEntries),
        (FilesClientError.server(statusCode: 422), L10n.Archive.unreadable),
        (FilesClientError.server(statusCode: 500), FilesClientError.server(statusCode: 500).userMessage),
        (URLError(.badURL), L10n.Archive.openArchiveFailed),
    ])
    func failureForAnErrorIsWorded(error: any Error, message: String) {
        #expect(ArchiveBrowserFeature.failure(for: error).message == message)
    }
}
