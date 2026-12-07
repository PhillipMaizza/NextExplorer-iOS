import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientItemArchiveTests: FilesClientLiveHarness {
        @Test
        func extractZipHitsPlainAPIExtractPathNotAPIFilesExtract() async throws {
            let json = try FilesClientFixture.itemMutationCompressedBundleDirectory.string()
            stub(statusCode: 201, body: Data(json.utf8))
            StubURLProtocol.capturedRequest = nil
            let item = FileItem(
                name: FilesClientTestValue.bundleName,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.archive
            )

            let extracted = try await makeClient().extractZip(serverURL, item, nil)

            #expect(extracted.name == "bundle")
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/files/zip/extract")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyJSON = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(bodyJSON["path"] == FilesClientTestValue.bundleName)
        }

        @Test
        func extractZipMapsUnsupportedFormatToAServerError() async throws {
            stub(statusCode: 415, body: Data())
            let item = FileItem(name: "bundle.rar", path: "", dateModified: MockDate.date, size: 0, kind: TestKind.rar)
            await #expect(throws: FilesClientError.server(statusCode: 415)) {
                _ = try await makeClient().extractZip(serverURL, item, nil)
            }
        }

        @Test
        func reserveFolderUploadSendsTheFolderAndAnswersTheReservedName() async throws {
            try stub(statusCode: 201, body: FilesClientFixture.itemMutationFolderUploadReserved.data())
            StubURLProtocol.capturedRequest = nil

            let name = try await makeClient().reserveFolderUpload(serverURL, TestFolder.inbox, SampleName.documents)

            #expect(name == "\(SampleName.documents) (1)")
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/upload/folder-session")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyJSON = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(bodyJSON == ["uploadTo": TestFolder.inbox, "sourceRoot": SampleName.documents])
        }

        @Test
        func compressItemSendsItemsAndDestinationAndDecodesTheNewArchive() async throws {
            let json = try FilesClientFixture.itemMutationCompressedDocumentsZip.string()
            stub(statusCode: 201, body: Data(json.utf8))
            StubURLProtocol.capturedRequest = nil
            let item = FileItem(
                name: SampleName.documents,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )

            let compressed = try await makeClient().compressItems(serverURL, [item])

            #expect(compressed.name == Constants.documentsArchive)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/files/zip/compress")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyJSON = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(bodyJSON["destination"] as? String == "")
            let items = try #require(bodyJSON["items"] as? [[String: String]])
            #expect(items == [["name": SampleName.documents, "path": ""]])
        }

        @Test
        func compressItemMapsReadOnlyDestinationToAServerError() async throws {
            stub(statusCode: 403, body: Data())
            let item = FileItem(
                name: SampleName.documents,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            await #expect(throws: FilesClientError.forbidden(message: nil)) {
                _ = try await makeClient().compressItems(serverURL, [item])
            }
        }

        @Test
        func compressItemDecodesTheDoneLineOfAnNDJSONProgressStream() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonCompressDone.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson; charset=utf-8"]
            )
            let item = FileItem(
                name: SampleName.documents,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )

            let compressed = try await makeClient().compressItems(serverURL, [item])

            #expect(compressed.name == Constants.documentsArchive)
            #expect(compressed.size == 157)
        }

        @Test
        func compressItemSurfacesTheErrorLineOfAnNDJSONStream() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonCompressError.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson"]
            )
            let item = FileItem(
                name: SampleName.documents,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            await #expect(throws: FilesClientError.serverMessage(statusCode: 500, message: "Disk full")) {
                _ = try await makeClient().compressItems(serverURL, [item])
            }
        }

        @Test
        func extractZipHereAsksForTheCurrentFolderAndAnswersEveryPlacedItem() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonExtractHereDone.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson"]
            )
            StubURLProtocol.capturedRequest = nil
            let archive = FileItem(
                name: "photos.zip",
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 10,
                kind: TestKind.archive
            )

            let extracted = try await makeClient().extractZipHere(serverURL, archive, nil)

            #expect(extracted.map(\.name) == ["a.jpg", "b.jpg"])
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyJSON = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(bodyJSON == ["path": archive.id, "destination": "current"])
        }

        @Test
        func extractZipDecodesTheDoneLineOfAnNDJSONProgressStream() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonExtractDone.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson"]
            )
            let archive = FileItem(
                name: "photos.zip",
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 10,
                kind: TestKind.archive
            )

            let extracted = try await makeClient().extractZip(serverURL, archive, nil)

            #expect(extracted.name == "photos")
            #expect(extracted.isDirectory)
        }

        @Test
        func anNDJSONStreamWithoutADoneLineIsADecodingError() throws {
            let data = try FilesClientFixture.itemMutationArchiveStartLine.data()
            #expect(throws: FilesClientError.self) {
                _ = try FilesService.decodeStreamedOperation(FilesService.CompressItemEnvelope.self, from: data)
            }
        }
    }
}

private enum Constants {
    static let documentsArchive = "Documents.zip"
}
