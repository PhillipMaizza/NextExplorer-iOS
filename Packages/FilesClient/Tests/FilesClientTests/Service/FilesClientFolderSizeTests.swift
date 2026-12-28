import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientFolderSizeTests: FilesClientLiveHarness {
        @Test
        func batchPostsThePathsAndKeysTheAnswerByTheRequestedPath() async throws {
            try prepare(statusCode: 200, fixture: .folderSizeBatch)

            let sizes = try await makeClient().folderSizes(serverURL, [TestFolder.docs, SampleName.photos])

            try expectRequest(.post, "/api/folder-size/batch")
            try expectJSONBody(["paths": [TestFolder.docs, SampleName.photos]])
            #expect(sizes[TestFolder.docs]?.sizeBytes == 4096)
            #expect(sizes[SampleName.photos]?.shownBytes == nil)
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
        func aRefusedRefreshSaysWhy() async throws {
            try prepare(statusCode: 400, fixture: .folderSizeErrorExcluded)

            await #expect(throws: FilesClientError.serverMessage(
                statusCode: 400,
                message: "Folder size indexing is excluded for this directory."
            )) {
                _ = try await makeClient().refreshFolderSize(serverURL, "Cache")
            }
        }
    }
}
