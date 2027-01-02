import CoreModels
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientTusChunkSizeTests: FilesClientTusSupport {
        @Test
        func aLargeFileGoesAsPiecesWhenTheAdminForcedChunking() async throws {
            resetStubs()
            try stubForcedChunking()
            let size = UploadMode.largeFileBytes + 1
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(
                204, headers: [TusUpload.Header.uploadOffset: String(size)]
            )
            let fileURL = try makeSparseFile(bytes: size)
            defer { try? FileManager.default.removeItem(at: fileURL) }

            try await makeClient().uploadFile(serverURL, fileURL, SampleName.notesText, TestFolder.inbox) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["GET", "POST", "PATCH"])
            #expect(StubURLProtocol.requests[1].url?.path == tusPath)
        }

        @Test
        func aRememberedChunkSizeRoutesTheNextLargeFileToPieces() async throws {
            resetStubs()
            let memory = UploadFallbackMemory(serverURL: serverURL)
            memory.mebibytes = 16
            defer { memory.mebibytes = nil }
            StubURLProtocol.methodStubs["GET /api/settings"] = try .init(
                statusCode: 200,
                headers: [HTTPHeaderField.contentType: MIMEType.json],
                body: FilesClientFixture.systemSettingsUploadsAutoFallback.data()
            )
            StubURLProtocol.methodStubs["POST \(tusPath)"] = tusStub(
                201, headers: [TusUpload.Header.location: uploadPath]
            )
            let size = UploadMode.largeFileBytes + 1
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(
                204, headers: [TusUpload.Header.uploadOffset: String(size)]
            )
            let fileURL = try makeSparseFile(bytes: size)
            defer { try? FileManager.default.removeItem(at: fileURL) }

            try await makeClient().uploadFile(serverURL, fileURL, SampleName.notesText, TestFolder.inbox) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["GET", "POST", "PATCH"])
        }

        @Test
        func aSmallFileGoesAsPiecesWhenTheAdminForcedChunking() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(
                204, headers: [TusUpload.Header.uploadOffset: "4"]
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }

            try await makeClient().uploadFile(serverURL, fileURL, SampleName.notesText, TestFolder.inbox) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["GET", "POST", "PATCH"])
        }

        @Test
        func anUploadCutOffByAnEndedProcessResumesFromTheServerOffset() async throws {
            resetStubs()
            StubURLProtocol.methodStubs["HEAD \(uploadPath)"] = tusStub(
                200, headers: [TusUpload.Header.uploadOffset: "2"]
            )
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(
                204, headers: [TusUpload.Header.uploadOffset: "4"]
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))
            let resume = try TusResumeMemory(
                serverURL: serverURL, scope: service.activeScope(), destination: TestFolder.inbox,
                fileName: SampleName.notesText, fingerprint: TusResumeMemory.fingerprint(of: fileURL, size: 4)
            )
            resume.uploadURL = TusUpload.uploadURL(serverURL: serverURL, location: uploadPath)
            defer { resume.uploadURL = nil }

            try await service.uploadChunked(
                FilesService.TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox, chunkSizeBytes: 4
                )
            ) { _ in }

            let sent = StubURLProtocol.requests
            #expect(sent.map(\.httpMethod) == ["HEAD", "PATCH"])
            #expect(sent[1].value(forHTTPHeaderField: TusUpload.Header.uploadOffset) == "2")
            #expect(resume.uploadURL == nil)
        }

        @Test
        func aSavedUploadWhoseCheckFailsForAnotherReasonIsNotReplacedByANewOne() async throws {
            resetStubs()
            StubURLProtocol.methodStubs["HEAD \(uploadPath)"] = tusStub(503)
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))
            let resume = try TusResumeMemory(
                serverURL: serverURL, scope: service.activeScope(), destination: TestFolder.inbox,
                fileName: SampleName.notesText, fingerprint: TusResumeMemory.fingerprint(of: fileURL, size: 4)
            )
            resume.uploadURL = TusUpload.uploadURL(serverURL: serverURL, location: uploadPath)
            defer { resume.uploadURL = nil }

            await #expect(throws: FilesClientError.server(statusCode: 503)) {
                try await service.uploadChunked(
                    FilesService.TusJob(
                        serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                        destination: TestFolder.inbox, chunkSizeBytes: 4
                    )
                ) { _ in }
            }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["HEAD"])
            #expect(resume.uploadURL != nil)
        }

        @Test
        func aPieceRefusedForItsSizeIsSentAgainSmaller() async throws {
            resetStubs()
            try stubForcedChunking()
            let size = UploadMode.largeFileBytes + 1
            StubURLProtocol.methodSequences["PATCH \(uploadPath)"] = [
                tusStub(413),
                tusStub(204, headers: [TusUpload.Header.uploadOffset: String(UploadMode.largeFileBytes)]),
                tusStub(204, headers: [TusUpload.Header.uploadOffset: String(size)]),
            ]
            let fileURL = try makeSparseFile(bytes: size)
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))

            try await service.uploadChunked(
                FilesService.TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox, chunkSizeBytes: 16 * UploadSettings.bytesPerMiB
                )
            ) { _ in }

            let offsets = StubURLProtocol.requests.filter { $0.httpMethod == HTTPMethod.patch.rawValue }
                .map { $0.value(forHTTPHeaderField: TusUpload.Header.uploadOffset) }
            #expect(offsets == ["0", "0", String(UploadMode.largeFileBytes)])
        }

        @Test
        func cancellingAnUploadAsksTheServerToDropIt() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.heldMethodKeys = ["PATCH \(uploadPath)"]
            StubURLProtocol.methodStubs["DELETE \(uploadPath)"] = tusStub(204)
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))
            let (arrivals, arrival) = AsyncStream.makeStream(of: Void.self)
            StubURLProtocol.onRequest = { arrival.yield() }
            defer { StubURLProtocol.onRequest = nil }
            let upload = Task {
                try await service.uploadChunked(
                    FilesService.TusJob(
                        serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                        destination: TestFolder.inbox, chunkSizeBytes: 4
                    )
                ) { _ in }
            }

            var iterator = arrivals.makeAsyncIterator()
            await iterator.next()
            await iterator.next()
            upload.cancel()
            _ = await upload.result
            await iterator.next()

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH", "DELETE"])
        }
    }
}
