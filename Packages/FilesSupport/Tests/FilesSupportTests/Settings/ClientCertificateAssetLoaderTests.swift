@testable import FilesSupport
import Foundation
import Testing
import TestUtils

@Suite("ClientCertificateAssetLoader")
struct ClientCertificateAssetLoaderTests {
    private struct RangeCase: Sendable, CustomTestStringConvertible {
        let offset: Int64
        let length: Int
        let toEnd: Bool
        let expected: String

        var testDescription: String {
            expected
        }
    }

    private struct LengthCase: Sendable, CustomTestStringConvertible {
        let status: Int
        let headers: [String: String]
        let expected: Int64?

        var testDescription: String {
            "\(status) \(headers)"
        }
    }

    private struct TypeCase: Sendable, CustomTestStringConvertible {
        let mimeType: String?
        let fileExtension: String
        let expected: String

        var testDescription: String {
            "\(mimeType ?? "no MIME type") .\(fileExtension)"
        }
    }

    @Test("Ranges ask for exactly what AVPlayer requested", arguments: [
        RangeCase(offset: 0, length: 2, toEnd: false, expected: "bytes=0-1"),
        RangeCase(offset: 1000, length: 500, toEnd: false, expected: "bytes=1000-1499"),
        RangeCase(offset: 1000, length: 500, toEnd: true, expected: "bytes=1000-"),
    ])
    private func ranges(testCase: RangeCase) {
        #expect(ClientCertificateAssetLoader
            .rangeHeader(offset: testCase.offset, length: testCase.length, toEnd: testCase.toEnd) == testCase.expected)
    }

    @Test("The total length comes from Content-Range, else the body length", arguments: [
        LengthCase(
            status: 206,
            headers: ["Content-Range": "bytes 0-1/52428800", "Content-Length": "2"],
            expected: 52_428_800
        ),
        LengthCase(status: 200, headers: ["Content-Length": "1234"], expected: 1234),
        LengthCase(status: 206, headers: ["Content-Range": "bytes 0-1/*", "Content-Length": "2"], expected: nil),
    ])
    private func totalLength(testCase: LengthCase) throws {
        let url = try #require(URL(string: "\(TestHost.serverURLString)/api/preview"))
        let response = try #require(HTTPURLResponse(
            url: url, statusCode: testCase.status, httpVersion: nil, headerFields: testCase.headers
        ))
        #expect(ClientCertificateAssetLoader.totalLength(of: response) == testCase.expected)
    }

    @Test("A generic MIME type falls back to the file extension", arguments: [
        TypeCase(mimeType: "video/mp4", fileExtension: "bin", expected: "public.mpeg-4"),
        TypeCase(mimeType: "application/octet-stream", fileExtension: TestKind.mov, expected: TestKind.quickTimeUTI),
        TypeCase(mimeType: nil, fileExtension: TestKind.mp3, expected: "public.mp3"),
    ])
    private func contentType(testCase: TypeCase) {
        #expect(ClientCertificateAssetLoader
            .contentType(mimeType: testCase.mimeType, fileExtension: testCase.fileExtension) == testCase.expected)
    }

    @Test("Only https URLs are rewritten to the loader scheme")
    func scheme() {
        let loader = ClientCertificateAssetLoader(
            remoteURL: URL(string: "\(TestHost.serverURLString)/api/preview?path=a.mp4")!, cookies: [],
            fileExtension: TestKind.video
        )
        #expect(loader?.asset.url.scheme == ClientCertificateAssetLoader.scheme)
        #expect(loader?.asset.url.query == "path=a.mp4")
        loader?.invalidate()
        #expect(ClientCertificateAssetLoader(
            remoteURL: URL(string: "http://\(TestHost.server)/a.mp4")!,
            cookies: [],
            fileExtension: TestKind.video
        ) == nil)
    }
}
