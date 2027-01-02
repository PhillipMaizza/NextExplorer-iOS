import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

/// Raw download, item download and multipart upload through `FilesClient.live` against a stubbed `URLSession`. Nested
/// in `FilesClientLiveTests` so it inherits `.serialized`: every live client suite shares
/// `StubURLProtocol`'s statics.
extension FilesClientLiveTests {
    struct FilesClientDownloadUploadTests: FilesClientLiveHarness {
        func makeTempFile(_ name: String, contents: String) throws -> URL {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(TestID.name())-\(name)")
            try Data(contents.utf8).write(to: url)
            return url
        }

        @Test
        func downloadRawFileHitsPlainAPIDownloadNotAPIFilesDownload() async throws {
            // Regression coverage: this endpoint's real path is `POST /api/download`; the
            // backend file lives at `routes/files/download.js` but is mounted at plain `/api` in
            // `routes/index.js`, not `/api/files`. Got this wrong once already (silent 404s on
            // every zip/rar/doc/docx preview until caught by live testing, not this test suite).
            stub(statusCode: 200, body: Data("raw file bytes".utf8))
            StubURLProtocol.capturedRequest = nil
            let name = "\(TestID.name()).\(TestKind.archive)"
            let item = FileItem(
                name: name,
                path: "Archives",
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.archive
            )

            _ = try await makeClient().downloadRawFile(serverURL, item)

            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/download")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyJSON = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(bodyJSON["path"] == "Archives/\(name)")
        }

        @Test
        func anOfflineDownloadFinishingAfterTheAccountChangedStoresNothing() async {
            stub(statusCode: 200, body: Data("offline bytes".utf8))
            let startScope = "offline-scope-a-\(TestID.name())"
            let scope = LockIsolated(startScope)
            StubURLProtocol.onRequest = { scope.setValue("offline-scope-b-\(TestID.name())") }
            defer { StubURLProtocol.onRequest = nil }
            let service = FilesService(
                networkClient: .live(protocolClasses: [StubURLProtocol.self]),
                activeScope: { scope.value }
            )
            let item = FileItem(
                name: "\(TestID.name()).\(TestKind.text)", path: TestFolder.docs,
                dateModified: MockDate.date, size: 13, kind: TestKind.text
            )
            defer { OfflineFileStore.liveValue.removeAccount(startScope) }

            await #expect(throws: CancellationError.self) {
                _ = try await service.offlineDownloadFile(serverURL: serverURL, item: item)
            }

            #expect(OfflineCache.localURL(for: item, scope: startScope) == nil)
        }

        @Test("Cancelling a direct upload while its copy is made stays a cancel, not a failure")
        func aCancelledDirectUploadIsNotAFailure() async throws {
            let source = try makeTempFile(TestFile.aText, contents: TestValue.payload)
            defer { try? FileManager.default.removeItem(at: source) }
            let service = FilesService(
                networkClient: .live(protocolClasses: [StubURLProtocol.self]),
                activeScope: { TestID.name() }
            )
            let task = Task {
                withUnsafeCurrentTask { $0?.cancel() }
                try await service.uploadDirect(
                    serverURL: serverURL, fileURL: source, fileName: TestFile.aText,
                    destination: TestFolder.docs, onProgress: { _ in }
                )
            }
            await #expect(throws: CancellationError.self) { try await task.value }
        }

        @Test("A download that lands after its account was wiped puts nothing back on the device")
        func anOfflineDownloadFinishingAfterAWipeStoresNothing() async {
            stub(statusCode: 200, body: Data(TestValue.payload.utf8))
            let scope = TestID.name()
            StubURLProtocol.onRequest = { CacheAccountScope.markWiped(scope) }
            defer { StubURLProtocol.onRequest = nil }
            let service = FilesService(
                networkClient: .live(protocolClasses: [StubURLProtocol.self]),
                activeScope: { scope }
            )
            let item = FileItem(
                name: TestFile.aText, path: TestFolder.docs,
                dateModified: MockDate.date, size: 7, kind: TestKind.text
            )
            defer { OfflineFileStore.liveValue.removeAccount(scope) }

            await #expect(throws: CancellationError.self) {
                _ = try await service.offlineDownloadFile(serverURL: serverURL, item: item)
            }

            #expect(OfflineCache.localURL(for: item, scope: scope) == nil)
        }

        @Test
        func downloadRawFileLowPrioritySharesTheCacheSlotWithDownloadRawFile() async throws {
            stub(statusCode: 200, body: Data("raw file bytes".utf8))
            let item = FileItem(
                name: "\(TestID.name()).\(TestKind.word)", path: TestFolder.docs,
                dateModified: MockDate.date, size: 14, kind: TestKind.word
            )
            let client = makeClient()

            StubURLProtocol.capturedRequest = nil
            let downloaded = try await client.downloadRawFileLowPriority(serverURL, item)
            defer { try? FileManager.default.removeItem(at: downloaded.deletingLastPathComponent()) }
            #expect(StubURLProtocol.capturedRequest?.url?.path == "/api/download")
            #expect(downloaded.pathExtension == TestKind.word)

            StubURLProtocol.capturedRequest = nil
            let interactive = try await client.downloadRawFile(serverURL, item)
            #expect(interactive == downloaded)
            #expect(StubURLProtocol.capturedRequest == nil)
        }

        @Test
        func aDownloadLandingAfterItsAccountWasWipedIsNotCached() async throws {
            stub(statusCode: 200, body: Data("raw file bytes".utf8))
            let item = FileItem(
                name: "\(TestID.name()).\(TestKind.word)", path: TestFolder.docs,
                dateModified: MockDate.date, size: 14, kind: TestKind.word
            )
            // A scope of its own, so marking it wiped touches no other test.
            let scope = TestID.name()
            let client = FilesClient.live(
                networkClient: .live(protocolClasses: [StubURLProtocol.self]),
                directoryCacheStore: .testValue,
                activeScope: { scope }
            )
            StubURLProtocol.onRequest = { CacheAccountScope.markWiped(scope) }
            defer { StubURLProtocol.onRequest = nil }

            await #expect(throws: CancellationError.self) {
                try await client.downloadRawFileLowPriority(serverURL, item)
            }

            StubURLProtocol.onRequest = nil
            StubURLProtocol.capturedRequest = nil
            let downloaded = try await client.downloadRawFileLowPriority(serverURL, item)
            defer { try? FileManager.default.removeItem(at: downloaded.deletingLastPathComponent()) }
            #expect(StubURLProtocol.capturedRequest != nil)
        }

        @Test
        func downloadRawFileMapsAccessDeniedToAServerError() async {
            stub(statusCode: 403, body: Data())
            let item = FileItem(
                name: "secret.docx",
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.word
            )
            await #expect(throws: FilesClientError.forbidden(message: nil)) {
                _ = try await makeClient().downloadRawFile(serverURL, item)
            }
        }

        @Test
        func downloadItemPostsTheFolderPathAndReturnsAFileTheCallerOwns() async throws {
            stub(
                statusCode: 200,
                body: Data(Constants.zipBytes.utf8),
                headers: [HTTPHeaderField.contentType: "application/zip"]
            )
            StubURLProtocol.capturedRequest = nil
            let folder = FileItem(
                name: SampleName.photos,
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )

            let url = try await makeClient().downloadItem(serverURL, folder) { _ in }
            defer { try? FileManager.default.removeItem(at: url) }

            #expect(try Data(contentsOf: url) == Data(Constants.zipBytes.utf8))
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/download")
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyJSON = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(bodyJSON == ["path": TestPath.filesPhotos])
        }

        @Test
        func downloadItemMapsAServerErrorAndLeavesNoFileBehind() async {
            stub(statusCode: 500, body: Data())
            let item = FileItem(
                name: TestFile.movie,
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 0,
                kind: TestKind.mkv
            )
            await #expect(throws: FilesClientError.server(statusCode: 500)) {
                _ = try await makeClient().downloadItem(serverURL, item) { _ in }
            }
        }

        @Test
        func uploadFilePostsAMultipartEnvelopeToTheUploadEndpoint() async throws {
            let responseJSON = try FilesClientFixture.uploadRenamedNotesCopy.string()
            stub(statusCode: 200, body: Data(responseJSON.utf8))
            StubURLProtocol.capturedRequest = nil
            let fileURL = try makeTempFile(SampleName.notesText, contents: Constants.uploadBody)
            defer { try? FileManager.default.removeItem(at: fileURL) }

            try await makeClient()
                .uploadFile(serverURL, fileURL, SampleName.notesText, TestFolder.inbox) { _ in }

            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            #expect(request.url?.path == "/api/upload")
            let contentType = try #require(request.value(forHTTPHeaderField: HTTPHeaderField.contentType))
            #expect(contentType.hasPrefix("multipart/form-data; boundary="))

            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyString = try #require(String(data: body, encoding: .utf8))
            // Text fields must precede the file part, and the file bytes are included verbatim.
            let uploadToRange = try #require(bodyString.range(of: "name=\"uploadTo\""))
            let fileDataRange = try #require(bodyString.range(of: "name=\"filedata\"; filename=\"notes.txt\""))
            #expect(uploadToRange.lowerBound < fileDataRange.lowerBound)
            #expect(bodyString.contains("\r\n\r\nInbox\r\n"))
            #expect(bodyString.contains("\r\n\r\nnotes.txt\r\n"))
            #expect(bodyString.contains(Constants.uploadBody))
        }

        @Test
        func uploadFileSanitizesQuotesAndNewlinesOutOfTheHeaderFilename() async throws {
            let responseJSON = try FilesClientFixture.uploadRenamedWeirdName.string()
            stub(statusCode: 200, body: Data(responseJSON.utf8))
            StubURLProtocol.capturedRequest = nil
            let fileURL = try makeTempFile("weird.txt", contents: "x")
            defer { try? FileManager.default.removeItem(at: fileURL) }

            try await makeClient().uploadFile(serverURL, fileURL, "we\"ir\nd.txt", TestFolder.inbox) { _ in }

            let body = try #require(StubURLProtocol.capturedRequestBody)
            let bodyString = try #require(String(data: body, encoding: .utf8))
            #expect(bodyString.contains("filename=\"we'ir d.txt\""))
            // The `relativePath` field keeps the quote for the server but never carries a line break.
            #expect(bodyString.contains("name=\"relativePath\"\r\n\r\nwe\"ir d.txt\r\n"))
        }

        @Test(
            "A connection lost after the whole file went out may have stored it, so it is not reported as offline",
            arguments: [
                (1.0, FilesClientError.timedOut),
                (0.5, .offline),
            ]
        )
        func aLostAnswerIsNotOffline(sent: Double, expected: FilesClientError) async throws {
            var networkClient = NetworkClient.live(protocolClasses: [StubURLProtocol.self])
            networkClient.upload = { _, _, onProgress in
                onProgress(sent)
                throw NetworkError.offline
            }
            let fileURL = try makeTempFile(SampleName.notesText, contents: Constants.uploadBody)
            defer { try? FileManager.default.removeItem(at: fileURL) }

            await #expect(throws: expected) {
                try await FilesService(networkClient: networkClient).uploadDirect(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox
                ) { _ in }
            }
        }

        @Test
        func uploadFileSurfacesTheServerMessageOnRejection() async throws {
            let errorJSON = try FilesClientFixture.uploadErrorForbidden.string()
            stub(statusCode: 403, body: Data(errorJSON.utf8))
            let fileURL = try makeTempFile(SampleName.notesText, contents: "x")
            defer { try? FileManager.default.removeItem(at: fileURL) }

            await #expect(throws: FilesClientError.forbidden(message: "Cannot upload files to this path.")) {
                try await makeClient().uploadFile(serverURL, fileURL, SampleName.notesText, TestFolder.inbox) { _ in }
            }
        }
    }
}

private enum Constants {
    static let uploadBody = "hello upload"
    static let zipBytes = "PK-zip-bytes"
}
