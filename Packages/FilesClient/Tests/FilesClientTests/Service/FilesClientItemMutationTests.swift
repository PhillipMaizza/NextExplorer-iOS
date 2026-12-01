import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

/// File and folder mutations (create, rename, delete, transfer, compress, extract) and metadata through
/// `FilesClient.live` against a stubbed `URLSession`. Nested in `FilesClientLiveTests` so it inherits `.serialized`:
/// every live client suite shares
/// `StubURLProtocol`'s statics.
extension FilesClientLiveTests {
    struct FilesClientItemMutationTests: FilesClientLiveHarness {
        @Test
        func createFilePostsTheParentAndNameAndDecodesTheItem() async throws {
            let body = try FilesClientFixture.itemMutationCreatedNotesTxt.data()
            stub(statusCode: 201, body: body)

            let item = try await makeClient().createFile(serverURL, TestFolder.docs, TestFile.notes)

            #expect(item.name == TestFile.notes)
            #expect(item.path == TestFolder.docs)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/files/file")
            let sent = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(JSONSerialization.jsonObject(with: sent) as? [String: String])
            #expect(json == ["path": TestFolder.docs, "name": TestFile.notes])
        }

        @Test
        func renameItemSendsTheParentPathOriginalNameAndNewNameAndDecodesTheRenamedItem() async throws {
            let renameJSON = try FilesClientFixture.itemMutationRenameVacation.data()
            stub(statusCode: 200, body: renameJSON)
            StubURLProtocol.capturedRequest = nil
            let item = FileItem(
                name: TestFile.vacationPhoto,
                path: TestFolder.photos,
                dateModified: MockDate.date,
                size: 1024,
                kind: TestKind.photo
            )
            let renamed = try await makeClient().renameItem(serverURL, item, Constants.vacationFile)
            #expect(renamed.name == Constants.vacationFile)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(json["path"] == TestFolder.photos)
            #expect(json["name"] == TestFile.vacationPhoto)
            #expect(json["newName"] == Constants.vacationFile)
        }

        @Test
        func renameItemMapsAConflictingNameToAServerError() async throws {
            stub(statusCode: 409, body: Data())
            let item = FileItem(
                name: TestFile.vacationPhoto,
                path: TestFolder.photos,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.photo
            )
            await #expect(throws: FilesClientError.server(statusCode: 409)) {
                _ = try await makeClient().renameItem(serverURL, item, "taken.jpg")
            }
        }

        @Test
        func deleteItemsSendsPathNameAndKindForEveryItem() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.commonSuccessNoItems.data())
            StubURLProtocol.capturedRequest = nil
            let first = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )
            let second = FileItem(
                name: TestFolder.photos,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            let outcome = try await makeClient().deleteItems(serverURL, [first, second], false, nil)
            #expect(outcome.items.isEmpty)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.delete.rawValue)
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: [[String: String]]])
            let items = try #require(json["items"])
            #expect(items.count == 2)
            #expect(items[0]["name"] == TestFile.aText)
            #expect(items[1]["kind"] == "directory")
            #expect(json["permanent"] == nil)
        }

        @Test
        func deleteItemsSendsPermanentOnlyWhenAskedAndReadsEachOutcome() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.itemMutationDeleteOutcomeMixed.data())
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )

            let outcome = try await makeClient().deleteItems(serverURL, [item], true, nil)

            #expect(outcome.items.map(\.status) == [.trashed, .deleted, .missing, .kept, .unknown])
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(json["permanent"] as? Bool == true)
        }

        @Test
        func deleteItemsPostsToTheStreamRouteAndReportsEachStep() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonDeleteDone.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson; charset=utf-8"]
            )
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )
            let steps = LockIsolated<[Double]>([])

            let outcome = try await makeClient().deleteItems(serverURL, [item], false) { fraction in
                steps.withValue { $0.append(fraction) }
            }

            #expect(outcome.items.map(\.status) == [.trashed, .trashed])
            #expect(steps.value == [0.5, 1])
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/files/delete-stream")
        }

        @Test
        func transferItemsReportsTheBytesCopiedAsAFraction() async throws {
            try stub(
                statusCode: 200,
                body: FilesClientFixture.itemMutationNdjsonMoveDone.data(),
                headers: [HTTPHeaderField.contentType: "application/x-ndjson; charset=utf-8"]
            )
            let item = FileItem(
                name: TestValue.outdated,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            let steps = LockIsolated<[Double]>([])

            let result = try await makeClient().transferItems(
                serverURL, [item], TestFolder.archive, .move
            ) { fraction in
                steps.withValue { $0.append(fraction) }
            }

            #expect(steps.value == [0, 1])
            #expect(result.movedCount == 1)
            #expect(StubURLProtocol.capturedRequest?.url?.path == "/api/files/move")
        }

        @Test
        func deleteItemsFallsBackToThePlainDeleteWhenTheStreamRouteIsMissing() async throws {
            stub(statusCode: 404, body: Data())
            let item = FileItem(
                name: TestFile.aText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )

            await #expect(throws: FilesClientError.server(statusCode: 404)) {
                _ = try await makeClient().deleteItems(serverURL, [item], false) { _ in }
            }

            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.delete.rawValue)
            #expect(request.url?.path == "/api/files")
        }

        @Test
        func deleteItemsMapsAForbiddenResponseToAServerError() async throws {
            stub(statusCode: 403, body: Data())
            let item = FileItem(
                name: "readonly.txt",
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.text
            )
            await #expect(throws: FilesClientError.forbidden(message: nil)) {
                _ = try await makeClient().deleteItems(serverURL, [item], false, nil)
            }
        }

        @Test
        func deleteItemsWithAnEmptyArrayStillSendsTheRequest() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.commonSuccessNoItems.data())
            StubURLProtocol.capturedRequest = nil
            _ = try await makeClient().deleteItems(serverURL, [], false, nil)
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: [[String: String]]])
            #expect(json["items"]?.isEmpty == true)
        }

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
            let result = try await makeClient().transferItems(serverURL, [item], TestFolder.documents, .copy, nil)
            #expect(result.destination == TestFolder.documents)
            #expect(result.movedCount == 1)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/files/copy")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(object["destination"] as? String == TestFolder.documents)
            let items = try #require(object["items"] as? [[String: String]])
            #expect(items.first?["path"] == TestFolder.inbox)
            #expect(items.first?["name"] == TestFile.aText)
        }

        @Test
        func recentDestinationsGetsTheRouteAndReturnsThePathsNewestFirst() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.itemMutationRecentDestinations.data())
            StubURLProtocol.capturedRequest = nil

            let paths = try await makeClient().recentDestinations(serverURL)

            #expect(paths == [TestPath.documentsWork, TestFolder.media])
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
                _ = try await makeClient().transferItems(serverURL, [item], TestFolder.documents, .copy, nil)
            }
        }

        @Test
        func fetchMetadataDecodesAPlainFileWithNoNestedMetadata() async throws {
            let json = try FilesClientFixture.metadataPlainFile.data()
            stub(statusCode: 200, body: json)
            let metadata = try await makeClient().fetchMetadata(serverURL, TestPath.docsNotes)
            #expect(metadata.name == TestFile.notes)
            #expect(metadata.image == nil)
        }

        @Test
        func fetchMetadataDecodesADirectorySummary() async throws {
            let json = try FilesClientFixture.metadataDirectorySummary.data()
            stub(statusCode: 200, body: json)
            let metadata = try await makeClient().fetchMetadata(serverURL, TestFolder.photos)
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

        @Test
        func extractZipHitsPlainAPIExtractPathNotAPIFilesExtract() async throws {
            // Regression coverage for a real bug this session: the endpoint is
            // `POST /api/files/zip/extract` (zip.js's own route path, mounted at plain `/api`):
            // easy to get subtly wrong the same way `downloadRawFile` originally was.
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

            let name = try await makeClient().reserveFolderUpload(serverURL, TestFolder.inbox, TestFolder.documents)

            #expect(name == "\(TestFolder.documents) (1)")
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/upload/folder-session")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyJSON = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(bodyJSON == ["uploadTo": TestFolder.inbox, "sourceRoot": TestFolder.documents])
        }

        @Test
        func compressItemSendsItemsAndDestinationAndDecodesTheNewArchive() async throws {
            let json = try FilesClientFixture.itemMutationCompressedDocumentsZip.string()
            stub(statusCode: 201, body: Data(json.utf8))
            StubURLProtocol.capturedRequest = nil
            let item = FileItem(
                name: TestFolder.documents,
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
            #expect(items == [["name": TestFolder.documents, "path": ""]])
        }

        @Test
        func compressItemMapsReadOnlyDestinationToAServerError() async throws {
            stub(statusCode: 403, body: Data())
            let item = FileItem(
                name: TestFolder.documents,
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
                name: TestFolder.documents,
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
                name: TestFolder.documents,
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
    static let testsFolder = "Tests"
    static let variousFolder = "Files/Various"
    static let vacationFile = "vacation-2024.jpg"
}
