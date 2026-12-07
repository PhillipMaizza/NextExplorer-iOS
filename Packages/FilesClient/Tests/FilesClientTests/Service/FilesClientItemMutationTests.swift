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

            let item = try await makeClient().createFile(serverURL, TestFolder.docs, SampleName.notesText)

            #expect(item.name == SampleName.notesText)
            #expect(item.path == TestFolder.docs)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/files/file")
            let sent = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(JSONSerialization.jsonObject(with: sent) as? [String: String])
            #expect(json == ["path": TestFolder.docs, "name": SampleName.notesText])
        }

        @Test
        func renameItemSendsTheParentPathOriginalNameAndNewNameAndDecodesTheRenamedItem() async throws {
            let renameJSON = try FilesClientFixture.itemMutationRenameVacation.data()
            stub(statusCode: 200, body: renameJSON)
            StubURLProtocol.capturedRequest = nil
            let item = FileItem(
                name: SampleName.vacationJPG,
                path: SampleName.photos,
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
            #expect(json["path"] == SampleName.photos)
            #expect(json["name"] == SampleName.vacationJPG)
            #expect(json["newName"] == Constants.vacationFile)
        }

        @Test
        func renameItemMapsAConflictingNameToAServerError() async throws {
            stub(statusCode: 409, body: Data())
            let item = FileItem(
                name: SampleName.vacationJPG,
                path: SampleName.photos,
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
                name: SampleName.photos,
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
            #expect(items[1]["kind"] == FileItem.directoryKind)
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
    }
}

private enum Constants {
    static let vacationFile = "vacation-2024.jpg"
}
