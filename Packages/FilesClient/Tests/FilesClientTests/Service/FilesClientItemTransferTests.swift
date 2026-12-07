import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientItemTransferTests: FilesClientLiveHarness {
        @Test
        func transferItemsCopyPostsToCopyEndpointWithItemsAndDestination() async throws {
            let json = try FilesClientFixture.itemMutationTransferCopyToDocuments.data()
            stub(statusCode: 200, body: json)
            StubURLProtocol.capturedRequest = nil
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.inbox,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )
            let result = try await makeClient().transferItems(serverURL, [item], SampleName.documents, .copy, nil)
            #expect(result.destination == SampleName.documents)
            #expect(result.movedCount == 1)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/files/copy")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(object["destination"] as? String == SampleName.documents)
            let items = try #require(object["items"] as? [[String: String]])
            #expect(items.first?["path"] == TestFolder.inbox)
            #expect(items.first?["name"] == TestFile.aText)
        }

        @Test
        func recentDestinationsGetsTheRouteAndReturnsThePathsNewestFirst() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.itemMutationRecentDestinations.data())
            StubURLProtocol.capturedRequest = nil

            let paths = try await makeClient().recentDestinations(serverURL)

            #expect(paths == [TestPath.documentsWork, SampleName.media])
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == "GET")
            #expect(request.url?.path == "/api/files/recent-destinations")
        }

        @Test
        func transferItemsMovePostsToMoveEndpoint() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.itemMutationTransferToArchive.data())
            StubURLProtocol.capturedRequest = nil
            let item = FileItem(
                name: TestValue.outdated,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            _ = try await makeClient().transferItems(serverURL, [item], TestFolder.archive, .move, nil)
            #expect(StubURLProtocol.capturedRequest?.url?.path == "/api/files/move")
        }

        @Test
        func transferItemsDecodesTheDoneLineOfAnNDJSONProgressStream() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonMoveDone.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson; charset=utf-8"]
            )
            let folder = FileItem(
                name: Constants.testsFolder,
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )

            let result = try await makeClient().transferItems(serverURL, [folder], Constants.variousFolder, .move, nil)

            #expect(result.destination == "Files/Various")
            #expect(result.items == [TransferResult.Entry(from: "Files/Tests", to: "Files/Various/Tests")])
        }

        @Test
        func transferItemsSurfacesTheErrorLineOfAnNDJSONStream() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonMoveError.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson"]
            )
            let folder = FileItem(
                name: Constants.testsFolder,
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            await #expect(throws: FilesClientError.serverMessage(
                statusCode: 500,
                message: "Not enough space on the destination."
            )) {
                _ = try await makeClient().transferItems(serverURL, [folder], Constants.variousFolder, .move, nil)
            }
        }

        @Test
        func transferItemsSurfacesAValidationMessageFromTheServer() async throws {
            try stub(
                statusCode: 500,
                body: FilesClientFixture.itemMutationErrorTransferToRoot.data()
            )
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.inbox,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )
            await #expect(throws: FilesClientError.serverMessage(
                statusCode: 500,
                message: "Cannot copy or move items to the root path."
            )) {
                _ = try await makeClient().transferItems(serverURL, [item], "", .move, nil)
            }
        }

        @Test
        func transferItemsMapsA401ToSessionExpired() async throws {
            stub(statusCode: 401, body: Data())
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.inbox,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )
            await #expect(throws: FilesClientError.sessionExpired) {
                _ = try await makeClient().transferItems(serverURL, [item], SampleName.documents, .copy, nil)
            }
        }

        @Test
        func fetchMetadataDecodesAPlainFileWithNoNestedMetadata() async throws {
            let json = try FilesClientFixture.metadataPlainFile.data()
            stub(statusCode: 200, body: json)
            let metadata = try await makeClient().fetchMetadata(serverURL, TestPath.docsNotes)
            #expect(metadata.name == SampleName.notesText)
            #expect(metadata.image == nil)
        }

        @Test
        func fetchMetadataDecodesADirectorySummary() async throws {
            let json = try FilesClientFixture.metadataDirectorySummary.data()
            stub(statusCode: 200, body: json)
            let metadata = try await makeClient().fetchMetadata(serverURL, SampleName.photos)
            #expect(metadata.directory?.fileCount == 42)
        }

        @Test
        func fetchMetadataPercentEncodesEachPathSegment() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.metadataHashTagDirectory.data())
            StubURLProtocol.capturedRequest = nil
            _ = try await makeClient().fetchMetadata(serverURL, "My Docs/#tag")
            let url = try #require(StubURLProtocol.capturedRequest?.url)
            #expect(url.pathComponents.contains("#tag"))
        }

        @Test
        func fetchMetadataMapsForbiddenToAServerError() async throws {
            stub(statusCode: 403, body: Data())
            await #expect(throws: FilesClientError.forbidden(message: nil)) {
                _ = try await makeClient().fetchMetadata(serverURL, "Private")
            }
        }
    }
}

private enum Constants {
    static let testsFolder = "Tests"
    static let variousFolder = "Files/Various"
}
