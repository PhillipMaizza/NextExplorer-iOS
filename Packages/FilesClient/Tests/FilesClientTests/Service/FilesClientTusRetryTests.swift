import CoreModels
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientTusRetryTests: FilesClientTusSupport {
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
        func anOffsetCheckThatFailsOnceIsRetriedToo() async throws {
            resetStubs()
            try stubForcedChunking()
            StubURLProtocol.methodSequences["PATCH \(uploadPath)"] = [
                tusStub(502),
                tusStub(204, headers: [TusUpload.Header.uploadOffset: "4"]),
            ]
            StubURLProtocol.methodSequences["HEAD \(uploadPath)"] = [
                tusStub(502),
                tusStub(200, headers: [TusUpload.Header.uploadOffset: "0"]),
            ]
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

            #expect(StubURLProtocol.requests.map(\.httpMethod) == ["POST", "PATCH", "HEAD", "HEAD", "PATCH"])
            #expect(clock.sleeps == [.milliseconds(500), .seconds(1)])
        }

        @Test
        func theRetryDelayDoublesFromHalfASecondAndStopsAtFourSeconds() {
            let delays = (1 ... 5).map { FilesService.tusRetryDelay(afterFailure: $0) }
            #expect(delays == [.milliseconds(500), .seconds(1), .seconds(2), .seconds(4), .seconds(4)])
        }
    }
}
