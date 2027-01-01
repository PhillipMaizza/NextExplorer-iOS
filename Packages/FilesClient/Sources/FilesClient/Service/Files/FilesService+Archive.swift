import CoreModels
import Foundation
import NetworkClient

extension FilesService {
    func listArchive(serverURL: URL, archive: FileItem, inside: String) async throws -> ArchiveListing {
        let url = try Self.url(
            serverURL: serverURL,
            path: APIPath.archiveList,
            items: [(QueryKey.path, archive.id), (QueryKey.inside, inside)]
        )
        return try await send(Self.makeRequest(url: url, method: .get), decoding: ArchiveListing.self)
    }

    func downloadArchiveEntry(serverURL: URL, archive: FileItem, entryPath: String) async throws -> URL {
        let url = try Self.url(
            serverURL: serverURL,
            path: APIPath.archiveEntry,
            items: [(QueryKey.path, archive.id), (QueryKey.entry, entryPath)]
        )
        return try await validatedDownload(Self.makeRequest(url: url, method: .get)) { _ in }
    }

    func extractArchiveEntries(serverURL: URL, archive: FileItem, entryPaths: [String]) async throws -> [FileItem] {
        let url = serverURL.appendingPathComponent(APIPath.archiveExtract)
        let request = try Self.jsonRequest(
            url: url,
            method: .post,
            isMutation: true,
            body: ArchiveExtractBody(path: archive.id, entries: entryPaths)
        )
        return try await sendStreamedOperation(request, decoding: ArchiveExtractEnvelope.self).items
    }
}
