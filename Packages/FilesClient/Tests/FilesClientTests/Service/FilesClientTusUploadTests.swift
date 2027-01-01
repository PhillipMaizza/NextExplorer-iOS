import CoreModels
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientTusUploadTests: FilesClientTusSupport {
        @Test
        func metadataCarriesTheNameDestinationAndRelativePathAsBase64() throws {
            let metadata = try TusUpload.metadata(fileName: "a b.txt", destination: "Inbox")
            let expected = [
                "filename \(Data("a b.txt".utf8).base64EncodedString())",
                "uploadTo \(Data("Inbox".utf8).base64EncodedString())",
                "relativePath \(Data("a b.txt".utf8).base64EncodedString())",
            ].joined(separator: ",")
            #expect(metadata == expected)
        }

        @Test
        func theLocationHeaderOnlyContributesItsIdentifier() {
            let own = TusUpload.uploadURL(serverURL: serverURL, location: "https://evil.example/api/upload/tus/abc123")
            #expect(own?.host == serverURL.host)
            #expect(own?.path == uploadPath)
            #expect(TusUpload.uploadURL(serverURL: serverURL, location: "/api/upload/tus/a?b=c") == nil)
            #expect(TusUpload.uploadURL(serverURL: serverURL, location: nil) == nil)
        }

        @Test
        func forcedChunkingSendsEachPieceFromTheServerOffset() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodSequences["PATCH \(uploadPath)"] = [
                tusStub(204, headers: [TusUpload.Header.uploadOffset: "6"]),
                tusStub(204, headers: [TusUpload.Header.uploadOffset: "10"]),
            ]
            let fileURL = try makeTempFile(contents: "0123456789")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            // Straight to the service so the chunk size can be a few bytes.
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))

            try await service.uploadChunked(
                FilesService.TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox, chunkSizeBytes: 6
                )
            ) { _ in }

            let sent = StubURLProtocol.requests
            #expect(sent.map(\.httpMethod) == ["POST", "PATCH", "PATCH"])
            #expect(sent[1].value(forHTTPHeaderField: TusUpload.Header.uploadOffset) == "0")
            #expect(sent[2].value(forHTTPHeaderField: TusUpload.Header.uploadOffset) == "6")
            #expect(sent.allSatisfy { $0.url?.host == serverURL.host })
        }

        @Test
        func aFailedPieceResumesFromTheOffsetTheServerReports() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodSequences["PATCH \(uploadPath)"] = [
                tusStub(503),
                tusStub(204, headers: [TusUpload.Header.uploadOffset: "4"]),
            ]
            StubURLProtocol.methodStubs["HEAD \(uploadPath)"] = tusStub(
                200, headers: [TusUpload.Header.uploadOffset: "0"]
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = makeTusService(clock: RecordingClock())

            try await service.uploadChunked(
                FilesService.TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox, chunkSizeBytes: 4
                )
            ) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH", "HEAD", "PATCH"])
        }

        @Test
        func aFinalizeFailureIsReportedAndNeverRetried() async throws {
            resetStubs()
            try stubForcedChunking()
            let reason = "The file was received, but it could not be put in its folder: the volume is read-only."
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(
                500,
                headers: [TusUpload.Header.finalizeError: reason.addingPercentEncoding(
                    withAllowedCharacters: .alphanumerics
                ) ?? reason]
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))

            await #expect(throws: FilesClientError.serverMessage(statusCode: 500, message: reason)) {
                try await service.uploadChunked(
                    FilesService.TusJob(
                        serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                        destination: TestFolder.inbox, chunkSizeBytes: 4
                    )
                ) { _ in }
            }
            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH"])
        }

        @Test
        func anUploadTheServerForgotIsStartedOnceMore() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodSequences["PATCH \(uploadPath)"] = [
                tusStub(404),
                tusStub(204, headers: [TusUpload.Header.uploadOffset: "4"]),
            ]
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))

            try await service.uploadChunked(
                FilesService.TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox, chunkSizeBytes: 4
                )
            ) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH", "POST", "PATCH"])
        }

        @Test
        func anEmptyFileCompletesWithTheCreateRequestAlone() async throws {
            resetStubs()
            try stubForcedChunking()
            let fileURL = try makeTempFile(contents: "")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))

            try await service.uploadChunked(
                FilesService.TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox, chunkSizeBytes: 4
                )
            ) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST"])
            #expect(StubURLProtocol.requests[0].value(forHTTPHeaderField: TusUpload.Header.uploadLength) == "0")
        }

        @Test
        func aRefusedDirectUploadFallsBackToChunksAndRemembersTheSize() async throws {
            resetStubs()
            let memory = UploadFallbackMemory(serverURL: serverURL)
            memory.mebibytes = nil
            defer { memory.mebibytes = nil }
            StubURLProtocol.methodStubs["POST /api/upload"] = try tusStub(
                413,
                body: FilesClientFixture.uploadErrorTooLarge.string()
            )
            StubURLProtocol.methodStubs["GET /api/settings"] = try .init(
                statusCode: 200,
                headers: [HTTPHeaderField.contentType: MIMEType.json],
                body: FilesClientFixture.systemSettingsUploadsAutoFallback.data()
            )
            StubURLProtocol.methodStubs["POST \(tusPath)"] = tusStub(
                201, headers: [TusUpload.Header.location: uploadPath]
            )
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(
                204, headers: [TusUpload.Header.uploadOffset: "4"]
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }

            try await makeClient().uploadFile(serverURL, fileURL, SampleName.notesText, TestFolder.inbox) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["GET", "POST", "GET", "POST", "PATCH"])
            #expect(memory.mebibytes == 96)
        }

        @Test
        func aRefusedDirectUploadStaysAnErrorWhenAutoFallbackIsOff() async throws {
            resetStubs()
            StubURLProtocol.methodStubs["POST /api/upload"] = try tusStub(
                413,
                body: FilesClientFixture.uploadErrorTooLarge.string()
            )
            StubURLProtocol.methodStubs["GET /api/settings"] = try .init(
                statusCode: 200, headers: [HTTPHeaderField.contentType: MIMEType.json],
                body: FilesClientFixture.commonEmptyObject.data()
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }

            await #expect(throws: FilesClientError.serverMessage(statusCode: 413, message: "too big")) {
                try await makeClient().uploadFile(serverURL, fileURL, SampleName.notesText, TestFolder.inbox) { _ in }
            }
        }

        @Test
        func aPlainTextServerErrorIsRetriedFromTheReportedOffset() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodSequences["PATCH \(uploadPath)"] = [
                tusStub(503, body: "Service Unavailable\n"),
                tusStub(204, headers: [TusUpload.Header.uploadOffset: "4"]),
            ]
            StubURLProtocol.methodStubs["HEAD \(uploadPath)"] = tusStub(
                200, headers: [TusUpload.Header.uploadOffset: "0"]
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let clock = RecordingClock()
            let service = makeTusService(clock: clock)

            try await service.uploadChunked(
                FilesService.TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                    destination: TestFolder.inbox, chunkSizeBytes: 4
                )
            ) { _ in }

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH", "HEAD", "PATCH"])
            #expect(clock.sleeps == [.milliseconds(500)])
        }

        @Test
        func retriesStopAfterThreeFailuresAndStorageFullIsNeverRetried() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(502)
            StubURLProtocol.methodStubs["HEAD \(uploadPath)"] = tusStub(
                200, headers: [TusUpload.Header.uploadOffset: "0"]
            )
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let clock = RecordingClock()
            let service = makeTusService(clock: clock)

            await #expect(throws: FilesClientError.server(statusCode: 502)) {
                try await service.uploadChunked(
                    FilesService.TusJob(
                        serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                        destination: TestFolder.inbox, chunkSizeBytes: 4
                    )
                ) { _ in }
            }
            #expect(StubURLProtocol.requests.count { $0.httpMethod == HTTPMethod.patch.rawValue } == 4)
            #expect(clock.sleeps == [.milliseconds(500), .seconds(1), .seconds(2)])

            StubURLProtocol.requests = []
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(507)
            await #expect(throws: FilesClientError.server(statusCode: 507)) {
                try await service.uploadChunked(
                    FilesService.TusJob(
                        serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                        destination: TestFolder.inbox, chunkSizeBytes: 4
                    )
                ) { _ in }
            }
            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH"])
        }

        @Test
        func theRetryDelayDoublesFromHalfASecondAndStopsAtFourSeconds() {
            let delays = (1 ... 5).map { FilesService.tusRetryDelay(afterFailure: $0) }
            #expect(delays == [.milliseconds(500), .seconds(1), .seconds(2), .seconds(4), .seconds(4)])
        }

        @Test("Cancelling one of two uploads of the same file leaves the other's data on the server")
        func cancellingOneUploadKeepsTheOther() async throws {
            resetStubs()
            try stubForcedChunking()
            let secondPath = "\(tusPath)/second"
            StubURLProtocol.methodSequences["POST \(tusPath)"] = [uploadPath, secondPath].map {
                tusStub(201, headers: [TusUpload.Header.location: "\(TestHost.exampleURLString)\($0)"])
            }
            StubURLProtocol.methodStubs["HEAD \(uploadPath)"] = tusStub(
                200,
                headers: [TusUpload.Header.uploadOffset: "0"]
            )
            StubURLProtocol.heldMethodKeys = ["PATCH \(uploadPath)", "PATCH \(secondPath)"]
            StubURLProtocol.pathStubs = [uploadPath: tusStub(204), secondPath: tusStub(204)]
            let (arrivals, arrived) = AsyncStream<Void>.makeStream()
            StubURLProtocol.onRequest = { arrived.yield() }
            let sent = { (method: HTTPMethod) in
                StubURLProtocol.requests.filter { $0.httpMethod == method.rawValue }.compactMap(\.url?.path)
            }
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))
            let job = FilesService.TusJob(
                serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                destination: TestFolder.inbox, chunkSizeBytes: 4
            )

            let first = Task { try await service.uploadChunked(job) { _ in } }
            for await _ in arrivals where sent(.patch).count == 1 { break }
            let second = Task { try await service.uploadChunked(job) { _ in } }
            for await _ in arrivals where sent(.patch).count == 2 { break }
            second.cancel()
            _ = await second.result
            for await _ in arrivals where !sent(.delete).isEmpty { break }

            #expect(!sent(.delete).contains(uploadPath))
            first.cancel()
            _ = await first.result
            for await _ in arrivals where sent(.delete).count == 2 { break }
            resetStubs()
        }

        @Test
        func anUploadForgottenTwiceFails() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodStubs["PATCH \(uploadPath)"] = tusStub(404)
            let fileURL = try makeTempFile(contents: "abcd")
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let service = FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))

            await #expect(throws: FilesClientError.server(statusCode: 404)) {
                try await service.uploadChunked(
                    FilesService.TusJob(
                        serverURL: serverURL, fileURL: fileURL, fileName: SampleName.notesText,
                        destination: TestFolder.inbox, chunkSizeBytes: 4
                    )
                ) { _ in }
            }
            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH", "POST", "PATCH"])
        }
    }
}
