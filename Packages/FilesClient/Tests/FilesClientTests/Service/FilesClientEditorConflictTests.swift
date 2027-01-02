import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

/// Editor ETag conflict detection (HEAD preflight, overwrite, ETag bookkeeping) through `FilesClient.live` against a
/// stubbed `URLSession`. Nested in `FilesClientLiveTests` so it inherits `.serialized`: every live client suite shares
/// `StubURLProtocol`'s statics.
extension FilesClientLiveTests {
    struct FilesClientEditorConflictTests: FilesClientLiveHarness {
        @Test
        func savingAnUnchangedFileRevalidatesWithTheOpenETagThenWrites() async throws {
            resetStubs()
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(statusCode: 304)
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                etag: #"W/"v2""#,
                fixture: .commonSuccessTrue
            )
            let client = makeClient()

            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)
            let saved = try await client.saveTextContent(
                serverURL,
                TestPath.docsNote,
                EditorText("new", etag: opened.etag)
            )
            _ = try await client.saveTextContent(
                serverURL,
                TestPath.docsNote,
                EditorText(TestValue.newer, etag: saved.etag)
            )

            let checks = StubURLProtocol.requests.filter { $0.httpMethod == HTTPMethod.head.rawValue }
            #expect(checks.map { $0.value(forHTTPHeaderField: HTTPHeaderField.ifNoneMatch) } == [
                #"W/"v1""#,
                #"W/"v2""#,
            ])
            #expect(checks.first?.url?.query == "path=Docs/n.txt")
            #expect(StubURLProtocol.requests.count { $0.httpMethod == HTTPMethod.put.rawValue } == 2)
            resetStubs()
        }

        @Test("A file someone else wrote right after the save keeps the next save from overwriting it")
        func aWriteThatLandsRightAfterTheSaveIsNotTakenForOurs() async throws {
            resetStubs()
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            StubURLProtocol.methodStubs[FilesClientTestValue.postEditor] = try editorStub(
                statusCode: 200,
                etag: #"W/"other""#,
                fixture: .editorContentTheirs
            )

            let saved = try await makeClient().saveTextContent(
                serverURL,
                TestPath.docsNote,
                EditorText(TestValue.mine)
            )

            #expect(saved == EditorText(TestValue.mine, etag: FilesService.offlineCopyETag))
            resetStubs()
        }

        @Test
        func savingAFileChangedOnTheServerThrowsOnceThenOverwrites() async throws {
            resetStubs()
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(
                statusCode: 200,
                etag: #"W/"other""#,
                fixture: .editorContentTheirs
            )
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            let client = makeClient()
            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)

            await #expect(throws: FilesClientError.changedOnServer) {
                _ = try await client.saveTextContent(
                    serverURL,
                    TestPath.docsNote,
                    EditorText(TestValue.mine, etag: opened.etag)
                )
            }
            #expect(!StubURLProtocol.requests.contains { $0.httpMethod == HTTPMethod.put.rawValue })

            _ = try await client.saveTextContent(serverURL, TestPath.docsNote, EditorText(TestValue.mine))
            #expect(StubURLProtocol.requests.count { $0.httpMethod == HTTPMethod.put.rawValue } == 1)
            resetStubs()
        }

        @Test("Opening the file again elsewhere does not make the first editor's older text pass as current")
        func aSaveIsCheckedAgainstTheTextItsOwnEditorOpened() async throws {
            resetStubs()
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(statusCode: 304)
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            let client = makeClient()
            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)
            StubURLProtocol.methodStubs["POST /api/editor"] = try editorStub(
                statusCode: 200,
                etag: #"W/"other""#,
                fixture: .editorContentTheirs
            )
            _ = try await client.fetchTextContent(serverURL, TestPath.docsNote)

            _ = try await client.saveTextContent(
                serverURL,
                TestPath.docsNote,
                EditorText(TestValue.mine, etag: opened.etag)
            )

            let head = StubURLProtocol.requests.first { $0.httpMethod == HTTPMethod.head.rawValue }
            #expect(head?.value(forHTTPHeaderField: HTTPHeaderField.ifNoneMatch) == #"W/"v1""#)
            resetStubs()
        }

        @Test
        func aFileDeletedOrRenamedOnTheServerIsAConflictThenOverwrites() async throws {
            resetStubs()
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(statusCode: 404)
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            let client = makeClient()
            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)

            await #expect(throws: FilesClientError.changedOnServer) {
                _ = try await client.saveTextContent(
                    serverURL,
                    TestPath.docsNote,
                    EditorText(TestValue.mine, etag: opened.etag)
                )
            }
            #expect(!StubURLProtocol.requests.contains { $0.httpMethod == HTTPMethod.put.rawValue })

            _ = try await client.saveTextContent(serverURL, TestPath.docsNote, EditorText(TestValue.mine))
            #expect(StubURLProtocol.requests.count { $0.httpMethod == HTTPMethod.put.rawValue } == 1)
            resetStubs()
        }

        @Test(arguments: [400, 413, 415, 422])
        func aClientErrorOnTheHeadPreflightIsInconclusiveSoItPromptsInsteadOfOverwriting(status: Int) async throws {
            resetStubs()
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(statusCode: status)
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            let client = makeClient()
            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)

            await #expect(throws: FilesClientError.changedOnServer) {
                _ = try await client.saveTextContent(
                    serverURL,
                    TestPath.docsNote,
                    EditorText(TestValue.mine, etag: opened.etag)
                )
            }
            #expect(!StubURLProtocol.requests.contains { $0.httpMethod == HTTPMethod.put.rawValue })
            resetStubs()
        }

        @Test
        func aSessionExpiredOnTheHeadPreflightSurfacesAsSessionExpiredNotAConflict() async throws {
            resetStubs()
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(statusCode: 401)
            let client = makeClient()
            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)

            await #expect(throws: FilesClientError.sessionExpired) {
                _ = try await client.saveTextContent(
                    serverURL,
                    TestPath.docsNote,
                    EditorText(TestValue.mine, etag: opened.etag)
                )
            }
            #expect(!StubURLProtocol.requests.contains { $0.httpMethod == HTTPMethod.put.rawValue })
            resetStubs()
        }

        @Test
        func aNewFileWithNoKnownETagIsSavedWithoutAPreflight() async throws {
            resetStubs()
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )

            _ = try await makeClient().saveTextContent(serverURL, TestPath.docsNew, EditorText(TestValue.mine))

            #expect(!StubURLProtocol.requests.contains { $0.httpMethod == HTTPMethod.head.rawValue })
            #expect(StubURLProtocol.requests.count { $0.httpMethod == HTTPMethod.put.rawValue } == 1)
            resetStubs()
        }

        @Test
        func theConflictCheckPercentEncodesPlusAmpersandHashPercentAndSpace() async throws {
            resetStubs()
            let path = "Docs/a+b & c#d%e.txt"
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(statusCode: 304)
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            let client = makeClient()
            let opened = try await client.fetchTextContent(serverURL, path)

            _ = try await client.saveTextContent(serverURL, path, EditorText("new", etag: opened.etag))

            let head = StubURLProtocol.requests.first { $0.httpMethod == HTTPMethod.head.rawValue }
            #expect(head?.url?.query == "path=Docs/a%2Bb%20%26%20c%23d%25e.txt")
            resetStubs()
        }

        @Test
        func aSaveWithoutAnETagInTheAnswerStillChecksTheNextSave() async throws {
            resetStubs()
            try stubEditorOpen()
            StubURLProtocol.methodStubs[FilesClientTestValue.headEditor] = try editorStub(statusCode: 304)
            StubURLProtocol.methodStubs[FilesClientTestValue.putEditor] = try editorStub(
                statusCode: 200,
                fixture: .commonSuccessTrue
            )
            let client = makeClient()
            let opened = try await client.fetchTextContent(serverURL, TestPath.docsNote)

            let saved = try await client.saveTextContent(
                serverURL,
                TestPath.docsNote,
                EditorText("one", etag: opened.etag)
            )
            _ = try await client.saveTextContent(serverURL, TestPath.docsNote, EditorText("two", etag: saved.etag))

            #expect(StubURLProtocol.requests.count { $0.httpMethod == HTTPMethod.head.rawValue } == 2)
            resetStubs()
        }

        private func stubEditorOpen() throws {
            StubURLProtocol.methodStubs[FilesClientTestValue.postEditor] = try editorStub(
                statusCode: 200,
                etag: #"W/"v1""#,
                fixture: .editorContentHi
            )
        }
    }
}
