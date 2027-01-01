import Foundation
@testable import NetworkClient
import Testing
import TestUtils

@Suite("NetworkClient timeout policy")
struct NetworkClientTimeoutTests {
    private let url = URL(string: Constants.transferURLString) ?? URL(filePath: "/")

    @Test(
        "only a timeout on a marked mutation is a timeout, every other connectivity failure is offline",
        arguments: [
            (URLError.Code.timedOut, true, NetworkError.timedOut),
            (.timedOut, false, .offline),
            (.notConnectedToInternet, true, .offline),
            (.notConnectedToInternet, false, .offline),
        ]
    )
    func connectivityFailuresMapByMutation(code: URLError.Code, isMutation: Bool, error: NetworkError) {
        #expect(NetworkError.from(URLError(code), url: url, isMutation: isMutation) == error)
    }

    @Test
    func markingAMutationGivesTheLongBudgetAndNothingElseDoes() {
        let marked = NetworkClient.markingAsMutation(URLRequest(url: url, method: .post))
        let plainPost = URLRequest(url: url, method: .post)

        #expect(marked.timeoutInterval == NetworkClient.mutationRequestTimeout)
        #expect(NetworkClient.isMutation(marked))
        #expect(!NetworkClient.isMutation(plainPost))
        #expect(!NetworkClient.isMutation(URLRequest(url: url, method: .delete)))
        #expect(NetworkClient.mutationRequestTimeout >= 120)
    }

    @Test
    func aLongerCallerTimeoutIsNeverShortened() {
        var request = URLRequest(url: url, method: .post)
        request.timeoutInterval = NetworkClient.mutationRequestTimeout * 2

        #expect(NetworkClient.markingAsMutation(request).timeoutInterval == NetworkClient.mutationRequestTimeout * 2)
    }
}

extension NetworkClientLiveTests {
    private var requestURL: URL {
        URL(string: Constants.transferURLString) ?? URL(filePath: "/")
    }

    @Test
    func aPostThatReadsKeepsTheInteractiveBudgetAndMapsATimeoutToOffline() async {
        StubURLProtocol.failure = URLError(.timedOut)
        let client = NetworkClient.live(protocolClasses: [StubURLProtocol.self])

        await #expect(throws: NetworkError.offline) {
            _ = try await client.send(URLRequest(url: requestURL, method: .post))
        }
        #expect(StubURLProtocol.capturedRequest?.timeoutInterval == URLRequest(url: requestURL).timeoutInterval)
        #expect(StubURLProtocol.capturedRequest.map { !NetworkClient.isMutation($0) } == true)
    }

    @Test
    func aMarkedMutationSendKeepsTheLongBudgetAndMapsATimeoutToTimedOut() async {
        StubURLProtocol.failure = URLError(.timedOut)
        let client = NetworkClient.live(protocolClasses: [StubURLProtocol.self])

        await #expect(throws: NetworkError.timedOut) {
            _ = try await client.send(NetworkClient.markingAsMutation(URLRequest(url: requestURL, method: .post)))
        }
        #expect(StubURLProtocol.capturedRequest?.timeoutInterval == NetworkClient.mutationRequestTimeout)
    }

    @Test
    func aStalledPostDownloadMapsToOfflineNotTimedOut() async {
        StubURLProtocol.failure = URLError(.timedOut)
        let client = NetworkClient.live(protocolClasses: [StubURLProtocol.self])
        let request = URLRequest(url: requestURL, method: .post)

        await #expect(throws: NetworkError.offline) {
            _ = try await client.download(request)
        }
        await #expect(throws: NetworkError.offline) {
            _ = try await client.downloadWithProgress(request) { _ in }
        }
        await #expect(throws: NetworkError.offline) {
            _ = try await client.lowPriorityDownload(request)
        }
    }

    @Test
    func anUploadAlwaysGetsTheLongBudgetAndATimeoutIsTimedOut() async throws {
        StubURLProtocol.failure = URLError(.timedOut)
        let client = NetworkClient.live(protocolClasses: [StubURLProtocol.self])
        let body = FileManager.default.temporaryDirectory.appendingPathComponent("upload-body-\(TestID.name())")
        try Data("x".utf8).write(to: body)
        defer { try? FileManager.default.removeItem(at: body) }

        await #expect(throws: NetworkError.timedOut) {
            _ = try await client.upload(URLRequest(url: requestURL, method: .post), body) { _ in }
        }
        #expect(StubURLProtocol.capturedRequest?.timeoutInterval == NetworkClient.mutationRequestTimeout)
    }
}

private enum Constants {
    static let transferURLString = "\(TestHost.exampleURLString)/api/files/transfer"
}
