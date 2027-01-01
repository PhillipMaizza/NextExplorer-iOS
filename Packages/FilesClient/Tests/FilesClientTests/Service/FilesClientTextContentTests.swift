import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

/// Text content reads and writes, including offline reads of a pinned copy, through `FilesClient.live` against a
/// stubbed `URLSession`. Nested in `FilesClientLiveTests` so it inherits `.serialized`: every live client suite shares
/// `StubURLProtocol`'s statics.
extension FilesClientLiveTests {
    struct FilesClientTextContentTests: FilesClientLiveHarness {
        func pinnedTextClient(scope: String, bytes: Data) throws -> FilesClient {
            let pinned = FileItem(
                name: TestFile.nText,
                path: TestFolder.docs,
                dateModified: MockDate.date,
                size: Int64(bytes.count),
                kind: TestKind.text
            )
            let source = FileManager.default.temporaryDirectory.appendingPathComponent("pin-text-\(TestID.name())")
            try bytes.write(to: source)
            _ = try OfflineCache.store(downloadedURL: source, item: pinned, scope: scope)
            StubURLProtocol.failure = URLError(.timedOut)
            return FilesClient.live(
                networkClient: .live(protocolClasses: [StubURLProtocol.self]),
                directoryCacheStore: .testValue,
                activeScope: { scope }
            )
        }

        @Test
        func fetchTextContentDecodesTheContentFieldAndSendsTheFullPath() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.textContentHelloWorld.data())
            StubURLProtocol.capturedRequest = nil

            let content = try await makeClient().fetchTextContent(serverURL, Constants.docsMarkdown)

            #expect(content == EditorText("hello\nworld"))
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(json["path"] == Constants.docsMarkdown)
        }

        @Test(arguments: [(400, TestFile.clip), (415, "binary.dat")])
        func fetchTextContentMapsTooLargeBinaryOrUnsupportedToAServerError(status: Int, name: String) async {
            stub(statusCode: status, body: Data())
            await #expect(throws: FilesClientError.server(statusCode: status)) {
                _ = try await makeClient().fetchTextContent(serverURL, name)
            }
        }

        @Test
        func saveTextContentSendsThePathAndContentAsAPUTBody() async throws {
            StubURLProtocol.stub = try .init(
                statusCode: 200,
                headers: [HTTPHeaderField.contentType: MIMEType.json, HTTPHeaderField.etag: Constants.etag],
                body: FilesClientFixture.commonSuccessTrue.data()
            )
            StubURLProtocol.failure = nil
            StubURLProtocol.capturedRequest = nil

            _ = try await makeClient().saveTextContent(
                serverURL,
                Constants.docsMarkdown,
                EditorText(Constants.updatedContent)
            )

            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.put.rawValue)
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(json["path"] == Constants.docsMarkdown)
            #expect(json["content"] == Constants.updatedContent)
        }

        @Test
        func saveTextContentMapsReadOnlyPathToAServerError() async {
            stub(statusCode: 403, body: Data())
            await #expect(throws: FilesClientError.forbidden(message: nil)) {
                _ = try await makeClient().saveTextContent(serverURL, "readonly/notes.md", EditorText("content"))
            }
        }

        @Test
        func saveTextContentWithEmptyContentStillSendsTheRequest() async throws {
            StubURLProtocol.stub = try .init(
                statusCode: 200,
                headers: [HTTPHeaderField.contentType: MIMEType.json, HTTPHeaderField.etag: Constants.etag],
                body: FilesClientFixture.commonSuccessTrue.data()
            )
            StubURLProtocol.failure = nil
            StubURLProtocol.capturedRequest = nil

            _ = try await makeClient().saveTextContent(serverURL, "Docs/empty.txt", EditorText(""))

            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(json["content"] == "")
        }

        @Test
        func anOfflineTextReadUsesThePinnedCopyOfTheCapturedScopeNotTheGlobalOne() async throws {
            resetStubs()
            let scope = "offline-text-\(TestID.name())"
            defer { OfflineCache.removeScope(scope) }
            let client = try pinnedTextClient(scope: scope, bytes: Data(Constants.pinnedText.utf8))

            #expect(try await client.fetchTextContent(serverURL, TestPath.docsNote).content == Constants.pinnedText)
            resetStubs()
        }

        @Test
        func savingAFileOpenedFromItsPinnedCopyAsksBeforeOverwritingTheServer() async throws {
            resetStubs()
            let scope = "offline-text-\(TestID.name())"
            defer { OfflineCache.removeScope(scope) }
            let client = try pinnedTextClient(scope: scope, bytes: Data(Constants.pinnedText.utf8))
            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)
            StubURLProtocol.failure = nil
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(
                statusCode: 200,
                etag: Constants.serverETag
            )
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            let puts = { StubURLProtocol.requests.count { $0.httpMethod == HTTPMethod.put.rawValue } }

            await #expect(throws: FilesClientError.changedOnServer) {
                _ = try await client.saveTextContent(
                    serverURL,
                    TestPath.docsNote,
                    EditorText(TestValue.mine, etag: opened.etag)
                )
            }
            #expect(puts() == 0, "a copy that may be older than the server's never overwrites it unasked")

            _ = try await client.saveTextContent(serverURL, TestPath.docsNote, EditorText(TestValue.mine))
            #expect(puts() == 1, "Overwrite after the prompt goes through")
            resetStubs()
        }

        @Test
        func anOfflineTextReadRefusesAPinnedCopyAboveTheBackendEditorCap() async throws {
            resetStubs()
            let scope = "offline-text-\(TestID.name())"
            defer { OfflineCache.removeScope(scope) }
            let cap = FilesService.EditorLimits.maxFileSizeBytes
            let client = try pinnedTextClient(scope: scope, bytes: Data(repeating: UInt8(ascii: "a"), count: cap + 1))

            await #expect(throws: FilesClientError.offline) {
                _ = try await client.fetchTextContent(serverURL, TestPath.docsNote)
            }
            resetStubs()
        }

        @Test
        func anOfflineTextReadAcceptsAPinnedCopyExactlyAtTheCap() async throws {
            resetStubs()
            let scope = "offline-text-\(TestID.name())"
            defer { OfflineCache.removeScope(scope) }
            let cap = FilesService.EditorLimits.maxFileSizeBytes
            let client = try pinnedTextClient(scope: scope, bytes: Data(repeating: UInt8(ascii: "a"), count: cap))

            #expect(try await client.fetchTextContent(serverURL, TestPath.docsNote).content.utf8.count == cap)
            resetStubs()
        }

        @Test
        func anOfflineTextReadRefusesBinaryBytesWithNulInsteadOfOpeningGarbage() async throws {
            resetStubs()
            let scope = "offline-text-\(TestID.name())"
            defer { OfflineCache.removeScope(scope) }
            let client = try pinnedTextClient(
                scope: scope,
                bytes: Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x01, 0x02, 0x00, 0xFF])
            )

            await #expect(throws: FilesClientError.offline) {
                _ = try await client.fetchTextContent(serverURL, TestPath.docsNote)
            }
            resetStubs()
        }

        @Test
        func aDirectlySeededInMemoryStoreIsVisibleToALiveClientUnderTheSameNonEmptyScope() async throws {
            resetStubs()
            let scope = "scope-seeded"
            let store = DirectoryCacheStore.inMemory(scope: scope)
            let seeded = BrowseResult(
                items: [FileItem(
                    name: Constants.cachedName,
                    path: TestFolder.docs,
                    dateModified: MockDate.date,
                    size: 1,
                    kind: TestKind.text
                )],
                access: FileAccess(
                    canRead: true,
                    canWrite: false,
                    canUpload: false,
                    canDelete: false,
                    canShare: false,
                    canDownload: true
                ),
                path: TestFolder.docs
            )
            store.write(
                serverURL: serverURL,
                path: TestFolder.docs,
                result: seeded,
                etag: #"W/"v1""#,
                fetchedAt: MockDate.date
            )
            StubURLProtocol.stub = .init(statusCode: 304, headers: [:], body: Data())
            let client = FilesClient.live(
                networkClient: .live(protocolClasses: [StubURLProtocol.self]),
                directoryCacheStore: store,
                activeScope: { scope }
            )

            let browsed = try await client.browse(serverURL, TestFolder.docs)

            #expect(browsed.items.map(\.name) == [Constants.cachedName])
            resetStubs()
        }
    }
}

private enum Constants {
    static let etag = #"W/"v1""#
    static let serverETag = #"W/"theirs""#
    static let cachedName = "cached.txt"
    static let pinnedText = "pinned text"
    static let updatedContent = "updated content"
    static let docsMarkdown = "Docs/notes.md"
}
