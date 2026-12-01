import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

/// Folder size reads and rescans through `FilesClient.live` against a stubbed `URLSession`.
extension FilesClientLiveTests {
    struct FilesClientFolderSizeTests: FilesClientLiveHarness {
        @Test
        func batchPostsThePathsAndKeysTheAnswerByTheRequestedPath() async throws {
            try prepare(statusCode: 200, fixture: .folderSizeBatch)

            let sizes = try await makeClient().folderSizes(serverURL, [TestFolder.docs, TestFolder.photos])

            try expectRequest(.post, "/api/folder-size/batch")
            try expectJSONBody(["paths": [TestFolder.docs, TestFolder.photos]])
            #expect(sizes[TestFolder.docs]?.sizeBytes == 4096)
            #expect(sizes[TestFolder.photos]?.shownBytes == nil)
        }

        @Test
        func onlyTheFirstFiveHundredPathsAreAsked() async throws {
            try prepare(statusCode: 200, fixture: .folderSizeBatch)
            let paths = (0 ..< 501).map { "Folder\($0)" }

            _ = try await makeClient().folderSizes(serverURL, paths)

            let sent = try #require(StubURLProtocol.capturedRequestBody)
            let object = try #require(JSONSerialization.jsonObject(with: sent) as? [String: [String]])
            #expect(object["paths"]?.count == 500)
            #expect(object["paths"]?.last == "Folder499")
        }

        @Test
        func refreshPostsTheFolderPathAndDecodesTheAcceptedEntry() async throws {
            try prepare(statusCode: 202, fixture: .folderSizeRefreshAccepted)

            let entry = try await makeClient().refreshFolderSize(serverURL, "Work/Docs")

            try expectRequest(.post, "/api/folder-size/refresh/Work/Docs")
            expectNoBody()
            #expect(entry.isDirty)
            #expect(entry.sizeBytes == 4096)
        }

        @Test
        func aRefusedRefreshSurfacesTheServerMessage() async throws {
            try prepare(statusCode: 400, fixture: .folderSizeErrorExcluded)

            let client = makeClient()
            await #expect(throws: FilesClientError.self) {
                _ = try await client.refreshFolderSize(serverURL, "Cache")
            }
        }
    }
}
