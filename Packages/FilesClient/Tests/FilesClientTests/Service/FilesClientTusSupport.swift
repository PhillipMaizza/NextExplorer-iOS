import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

protocol FilesClientTusSupport: FilesClientLiveHarness {}

extension FilesClientTusSupport {
    var tusPath: String {
        "/api/upload/tus"
    }

    var uploadPath: String {
        "/api/upload/tus/abc123"
    }

    func makeTusService(clock: RecordingClock) -> FilesService {
        withDependencies {
            $0.continuousClock = clock
        } operation: {
            FilesService(networkClient: .live(protocolClasses: [StubURLProtocol.self]))
        }
    }

    func makeTempFile(contents: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(TestID.name())-tus.bin")
        try Data(contents.utf8).write(to: url)
        return url
    }

    func tusStub(_ status: Int, headers: [String: String] = [:], body: String = "") -> StubURLProtocol
        .Stub
    {
        .init(statusCode: status, headers: headers, body: Data(body.utf8))
    }

    func stubForcedChunking() throws {
        let settings = try FilesClientFixture.systemSettingsUploadsChunked.data()
        StubURLProtocol.methodStubs["GET /api/settings"] = .init(
            statusCode: 200, headers: [HTTPHeaderField.contentType: MIMEType.json], body: settings
        )
        StubURLProtocol.methodStubs["POST \(tusPath)"] = tusStub(
            201, headers: [TusUpload.Header.location: "\(TestHost.exampleURLString)\(uploadPath)"]
        )
    }

    func makeSparseFile(bytes: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(TestID.name())-big.bin")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let handle = try FileHandle(forWritingTo: url)
        try handle.truncate(atOffset: UInt64(bytes))
        try handle.close()
        return url
    }
}
