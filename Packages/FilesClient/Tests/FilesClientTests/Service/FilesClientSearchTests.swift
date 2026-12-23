import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientSearchTests: FilesClientLiveHarness {
        @Test
        func searchOmitsPathAndLimitQueryItemsWhenNotProvided() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.commonItemsEmpty.data())
            StubURLProtocol.capturedRequest = nil
            _ = try await makeClient().search(serverURL, "", "vacation", nil)
            let url = try #require(StubURLProtocol.capturedRequest?.url)
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(queryItems.contains(URLQueryItem(name: "q", value: "vacation")))
            #expect(!queryItems.contains { $0.name == "path" })
            #expect(!queryItems.contains { $0.name == "limit" })
        }

        @Test
        func searchSendsATwoLetterTermAsAShapeForNames() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.commonItemsEmpty.data())
            StubURLProtocol.capturedRequest = nil
            _ = try await makeClient().search(serverURL, "", TestSearch.twoLetterTerm, nil)
            let url = try #require(StubURLProtocol.capturedRequest?.url)
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(queryItems.contains(URLQueryItem(name: "q", value: TestSearch.twoLetterQuery)))
        }

        @Test
        func searchIncludesPathAndLimitWhenProvided() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.commonItemsEmpty.data())
            StubURLProtocol.capturedRequest = nil
            _ = try await makeClient().search(serverURL, SampleName.photos, "vacation", 50)
            let url = try #require(StubURLProtocol.capturedRequest?.url)
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(queryItems.contains(URLQueryItem(name: "path", value: SampleName.photos)))
            #expect(queryItems.contains(URLQueryItem(name: "limit", value: "50")))
        }

        @Test
        func searchKeepsAPlusAndAnAmpersandInsideTheTerm() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.commonItemsEmpty.data())
            StubURLProtocol.capturedRequest = nil
            StubURLProtocol.requests = []
            _ = try await makeClient().search(serverURL, "", Constants.reservedTerm, nil)
            let queries = StubURLProtocol.requests.compactMap { $0.url?.query(percentEncoded: true) }
            #expect(Set(queries) == [Constants.reservedTermQuery, Constants.reservedWordsQuery])
        }

        @Test
        func previewAndRawURLsKeepAPlusInsideThePath() throws {
            let item = FileItem(
                name: Constants.plusName,
                path: "",
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )
            let preview = try #require(FilesClient.previewURL(serverURL: serverURL, item: item))
            let raw = try #require(FilesClient.rawFileURL(serverURL: serverURL, item: item))
            #expect(preview.query(percentEncoded: true) == Constants.plusNameQuery)
            #expect(raw.query(percentEncoded: true) == Constants.plusNameQuery)
        }

        @Test
        func searchKeepsTheServerOrderAndSaysWhyItFallsShort() async throws {
            let body = try FilesClientFixture.searchMixedMatches.string()
            stub(statusCode: 200, body: Data(body.utf8))
            let page = try await makeClient().search(serverURL, "", "zeta", 2)
            #expect(page.items.map(\.name) == ["zeta.txt", TestFile.alphaText])
            #expect(page.items.map(\.matchKind) == [.name, .contents])
            #expect(!page.isTruncated)
            #expect(!page.isComplete)
            #expect(page.limit == 2)
        }

        @Test
        func searchFromAnOlderServerReadsAsComplete() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.searchSingleDirectory.data())
            let page = try await makeClient().search(serverURL, "", "abc", nil)
            #expect(page.isComplete)
            #expect(!page.isTruncated)
            #expect(page.items.first?.matchKind == nil)
        }
    }
}

private enum Constants {
    static let reservedTerm = "C++ a&b"
    static let reservedTermQuery = "q=C%2B%2B%20a%26b"
    static let reservedWordsQuery = "q=%2AC%2B%2B%2Aa%26b%2A"
    static let plusName = "a+b.txt"
    static let plusNameQuery = "path=a%2Bb.txt"
}
