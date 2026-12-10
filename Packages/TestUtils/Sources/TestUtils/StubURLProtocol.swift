import Foundation

/// Safe only because every suite that sets these statics is declared `@Suite(.serialized)`: tests never run
/// concurrently against this shared state.
public final class StubURLProtocol: URLProtocol {
    public struct Stub {
        let statusCode: Int
        let headers: [String: String]
        let body: Data

        public init(statusCode: Int, headers: [String: String], body: Data) {
            self.statusCode = statusCode
            self.headers = headers
            self.body = body
        }
    }

    public nonisolated(unsafe) static var stub: Stub?
    /// Per URL path answers that win over `stub`, for flows that make more than one request.
    public nonisolated(unsafe) static var pathStubs: [String: Stub] = [:]
    /// Per `"METHOD /path"` answers that win over `pathStubs`, for flows that read and write one URL.
    public nonisolated(unsafe) static var methodStubs: [String: Stub] = [:]
    /// Per `"METHOD /path"` answers handed out one per request, in order, before `methodStubs` takes over.
    public nonisolated(unsafe) static var methodSequences: [String: [Stub]] = [:]
    /// `"METHOD /path"` keys whose requests are recorded and then left unanswered until cancelled.
    public nonisolated(unsafe) static var heldMethodKeys: Set<String> = []
    /// Every intercepted request in order, for tests asserting on a multi request flow.
    /// Guarded by a lock: URLSession appends from its own thread while tests poll for requests.
    private nonisolated(unsafe) static var recordedRequests: [URLRequest] = []
    private static let requestsLock = NSLock()
    public static var requests: [URLRequest] {
        get { requestsLock.withLock { recordedRequests } }
        set { requestsLock.withLock { recordedRequests = newValue } }
    }

    public nonisolated(unsafe) static var failure: URLError?
    /// Runs as each request arrives, for tests that change app state while a transfer is in flight.
    public nonisolated(unsafe) static var onRequest: (@Sendable () -> Void)?
    /// Last intercepted request, for tests asserting on URL/method/body construction.
    public nonisolated(unsafe) static var capturedRequest: URLRequest?
    public nonisolated(unsafe) static var capturedRequestBody: Data?

    override public class func canInit(with _: URLRequest) -> Bool {
        true
    }

    override public class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override public func startLoading() {
        Self.capturedRequest = request
        Self.requestsLock.withLock { Self.recordedRequests.append(request) }
        Self.capturedRequestBody = request.httpBody ?? request.httpBodyStream.map(Self.readBody)
        Self.onRequest?()
        if let failure = Self.failure {
            client?.urlProtocol(self, didFailWithError: failure)
            return
        }
        let methodKey = "\(request.httpMethod ?? "GET") \(request.url?.path ?? "")"
        if Self.heldMethodKeys.contains(methodKey) {
            return
        }
        guard let url = request.url, let stub = Self.nextStub(methodKey: methodKey, path: url.path) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: stub.statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: stub.headers
        ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: stub.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override public func stopLoading() {}

    private static func readBody(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4_096
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: bufferSize)
            if read <= 0 {
                break
            }
            data.append(buffer, count: read)
        }
        return data
    }

    private static func nextStub(methodKey: String, path: String) -> Stub? {
        var sequenced: Stub?
        if var queue = methodSequences[methodKey], !queue.isEmpty {
            sequenced = queue.removeFirst()
            methodSequences[methodKey] = queue
        }
        return sequenced ?? methodStubs[methodKey] ?? pathStubs[path] ?? stub
    }
}
