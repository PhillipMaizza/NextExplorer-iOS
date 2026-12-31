import Foundation
import Synchronization

/// Safe only because every suite that sets these statics is declared `@Suite(.serialized)`: tests never run
/// concurrently against this shared state.
public final class StubURLProtocol: URLProtocol {
    public struct Stub: Sendable {
        let statusCode: Int
        let headers: [String: String]
        let body: Data

        public init(statusCode: Int, headers: [String: String], body: Data) {
            self.statusCode = statusCode
            self.headers = headers
            self.body = body
        }
    }

    private struct State {
        var stub: Stub?
        var pathStubs: [String: Stub] = [:]
        var methodStubs: [String: Stub] = [:]
        var methodSequences: [String: [Stub]] = [:]
        var heldMethodKeys: Set<String> = []
        var failure: URLError?
        var onRequest: (@Sendable () -> Void)?
        var capturedRequest: URLRequest?
        var capturedRequestBody: Data?
        var requests: [URLRequest] = []
    }

    private static let state = Mutex(State())

    public static var stub: Stub? {
        get { state.withLock { $0.stub } }
        set { state.withLock { $0.stub = newValue } }
    }

    /// Per URL path answers that win over `stub`, for flows that make more than one request.
    public static var pathStubs: [String: Stub] {
        get { state.withLock { $0.pathStubs } }
        set { state.withLock { $0.pathStubs = newValue } }
    }

    /// Per `"METHOD /path"` answers that win over `pathStubs`, for flows that read and write one URL.
    public static var methodStubs: [String: Stub] {
        get { state.withLock { $0.methodStubs } }
        set { state.withLock { $0.methodStubs = newValue } }
    }

    /// Per `"METHOD /path"` answers handed out one per request, in order, before `methodStubs` takes over.
    public static var methodSequences: [String: [Stub]] {
        get { state.withLock { $0.methodSequences } }
        set { state.withLock { $0.methodSequences = newValue } }
    }

    /// `"METHOD /path"` keys whose requests are recorded and then left unanswered until cancelled.
    public static var heldMethodKeys: Set<String> {
        get { state.withLock { $0.heldMethodKeys } }
        set { state.withLock { $0.heldMethodKeys = newValue } }
    }

    /// Every intercepted request in order, for tests asserting on a multi request flow.
    public static var requests: [URLRequest] {
        get { state.withLock { $0.requests } }
        set { state.withLock { $0.requests = newValue } }
    }

    public static var failure: URLError? {
        get { state.withLock { $0.failure } }
        set { state.withLock { $0.failure = newValue } }
    }

    /// Runs as each request arrives, for tests that change app state while a transfer is in flight.
    public static var onRequest: (@Sendable () -> Void)? {
        get { state.withLock { $0.onRequest } }
        set { state.withLock { $0.onRequest = newValue } }
    }

    /// Last intercepted request, for tests asserting on URL/method/body construction.
    public static var capturedRequest: URLRequest? {
        get { state.withLock { $0.capturedRequest } }
        set { state.withLock { $0.capturedRequest = newValue } }
    }

    public static var capturedRequestBody: Data? {
        get { state.withLock { $0.capturedRequestBody } }
        set { state.withLock { $0.capturedRequestBody = newValue } }
    }

    override public class func canInit(with _: URLRequest) -> Bool {
        true
    }

    override public class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override public func startLoading() {
        Self.capturedRequest = request
        Self.state.withLock { $0.requests.append(request) }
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
        state.withLock { state in
            if state.methodSequences[methodKey]?.isEmpty == false {
                return state.methodSequences[methodKey]?.removeFirst()
            }
            return state.methodStubs[methodKey] ?? state.pathStubs[path] ?? state.stub
        }
    }
}
