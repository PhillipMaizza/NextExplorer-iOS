import CoreModels
import Foundation

private enum Constants {
    static let interactiveRequestTimeout: TimeInterval = 15
    static let lowPriorityRequestTimeout: TimeInterval = 60
    static let lowPriorityMaxConnectionsPerHost = 2
    static let downloadRequestTimeout: TimeInterval = 60
}

struct LiveNetwork: Sendable {
    let certificates: ClientCertificateChallengeHandler
    let trustedServers: TrustedServerStore
    let maxInMemoryResponseBytes: Int
    let session: ReplaceableSession
    let lowPrioritySession: ReplaceableSession
    let downloadSession: ReplaceableSession

    init(
        trustEvaluator: ServerTrustEvaluating,
        certificates: ClientCertificateChallengeHandler,
        trustedServers: TrustedServerStore,
        cookieStorage: HTTPCookieStorage,
        protocolClasses: [AnyClass],
        maxInMemoryResponseBytes: Int
    ) {
        func makeConfiguration(
            requestTimeout: TimeInterval,
            maxConnectionsPerHost: Int? = nil
        ) -> URLSessionConfiguration {
            let configuration = URLSessionConfiguration.default
            configuration.urlCache = nil
            configuration.httpCookieStorage = cookieStorage
            configuration.httpCookieAcceptPolicy = .always
            configuration.httpShouldSetCookies = true
            configuration.timeoutIntervalForRequest = requestTimeout
            if let maxConnectionsPerHost {
                configuration.httpMaximumConnectionsPerHost = maxConnectionsPerHost
            }
            if !protocolClasses.isEmpty {
                configuration.protocolClasses = protocolClasses
            }
            return configuration
        }

        let delegate = URLSessionAuthDelegate(trustEvaluator: trustEvaluator, certificates: certificates)
        session = ReplaceableSession(
            configuration: makeConfiguration(requestTimeout: Constants.interactiveRequestTimeout),
            delegate: delegate
        )
        lowPrioritySession = ReplaceableSession(
            configuration: makeConfiguration(
                requestTimeout: Constants.lowPriorityRequestTimeout,
                maxConnectionsPerHost: Constants.lowPriorityMaxConnectionsPerHost
            ),
            delegate: delegate
        )
        downloadSession = ReplaceableSession(
            configuration: makeConfiguration(requestTimeout: Constants.downloadRequestTimeout),
            delegate: delegate
        )
        certificates.replaceOnCertificateChange([session, lowPrioritySession, downloadSession])
        self.certificates = certificates
        self.trustedServers = trustedServers
        self.maxInMemoryResponseBytes = maxInMemoryResponseBytes
    }

    func accepted(
        _ response: URLResponse?, body: @autoclosure () -> Data, for request: URLRequest
    ) throws -> HTTPURLResponse {
        guard let httpResponse = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
        if let error = certificates.certificateError(
            status: httpResponse.statusCode, bodyPrefix: body(), url: request.url
        ) {
            throw error
        }
        certificates.recordResponse(for: request.url)
        return httpResponse
    }

    func finishDownload(
        _ request: URLRequest, temporaryURL: URL, response: URLResponse?
    ) throws -> (URL, HTTPURLResponse) {
        let httpResponse: HTTPURLResponse
        do {
            httpResponse = try accepted(response, body: NetworkClient.prefix(of: temporaryURL), for: request)
        } catch {
            try? FileManager.default.removeItem(at: temporaryURL)
            throw error
        }
        let stableURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(NetworkClient.temporaryDownloadName())
        do {
            try FileManager.default.moveItem(at: temporaryURL, to: stableURL)
        } catch {
            try? FileManager.default.removeItem(at: temporaryURL)
            throw NetworkError.transport(error.localizedDescription)
        }
        return (stableURL, httpResponse)
    }

    func sendInMemory(
        _ request: URLRequest, using session: ReplaceableSession, onLine: (@Sendable (Data) -> Void)? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        let body: Data
        let response: URLResponse?
        do {
            (body, response) = try await run(on: session) { session, finish in
                let task = session.dataTask(with: request)
                task.delegate = LineStreamDelegate(maxBytes: maxInMemoryResponseBytes, onLine: onLine, finish: finish)
                return task
            }
        } catch {
            throw networkError(error, for: request, isMutation: NetworkClient.isMutation(request))
        }
        return try (body, accepted(response, body: body, for: request))
    }

    func sendLines(
        _ request: URLRequest, onLine: @escaping @Sendable (Data) -> Void
    ) async throws -> (Data, HTTPURLResponse) {
        try await sendInMemory(request, using: session, onLine: onLine)
    }

    private func run<Value: Sendable>(
        on session: ReplaceableSession,
        _ makeTask: (URLSession, @escaping @Sendable (Result<Value, any Error>) -> Void) -> URLSessionTask
    ) async throws -> Value {
        let holder = DownloadTaskHolder()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = session.makeTask { makeTask($0) { continuation.resume(with: $0) } }
                if holder.store(task) {
                    task.resume()
                } else {
                    task.cancel()
                }
            }
        } onCancel: {
            holder.cancel()
        }
    }

    private func networkError(_ error: any Error, for request: URLRequest, isMutation: Bool = false) -> any Error {
        error is NetworkError
            ? error
            : NetworkError.from(
                error,
                url: request.url,
                isMutation: isMutation,
                certificates: certificates,
                trustedServers: trustedServers
            )
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await sendInMemory(request, using: session)
    }

    func lowPrioritySend(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await sendInMemory(request, using: lowPrioritySession)
    }

    func download(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) {
        try await streamToFile(request, using: downloadSession)
    }

    func lowPriorityDownload(_ request: URLRequest) async throws -> (URL, HTTPURLResponse) {
        try await streamToFile(request, using: lowPrioritySession)
    }

    func upload(
        _ originalRequest: URLRequest,
        _ bodyFileURL: URL,
        _ onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> (Data, HTTPURLResponse) {
        let request = NetworkClient.markingAsMutation(originalRequest)
        let data: Data
        let response: URLResponse?
        do {
            (data, response) = try await run(on: session) { session, finish in
                let task = session.uploadTask(with: request, fromFile: bodyFileURL) { data, response, error in
                    finish(error.map(Result.failure) ?? .success((data ?? Data(), response)))
                }
                task.delegate = UploadProgressDelegate(onProgress: onProgress)
                return task
            }
        } catch {
            throw networkError(error, for: request, isMutation: true)
        }
        return try (data, accepted(response, body: data, for: request))
    }

    func streamToFile(
        _ request: URLRequest,
        using session: ReplaceableSession,
        onProgress: (@Sendable (TransferProgress) -> Void)? = nil
    ) async throws -> (URL, HTTPURLResponse) {
        let observationBox = ProgressObservationBox()
        let throttle = onProgress.map { ProgressThrottle(onProgress: $0) }
        defer { observationBox.invalidate() }
        do {
            return try await run(on: session) { session, finish in
                let task = session.downloadTask(with: request) { temporaryURL, response, error in
                    finish(Result {
                        if let error {
                            throw error
                        }
                        guard let temporaryURL else { throw NetworkError.invalidResponse }
                        return try finishDownload(request, temporaryURL: temporaryURL, response: response)
                    })
                }
                if let throttle {
                    observationBox.set(task.observe(\.countOfBytesReceived, options: [.new]) { task, _ in
                        let expected = task.countOfBytesExpectedToReceive
                        throttle.report(TransferProgress(
                            receivedBytes: task.countOfBytesReceived,
                            expectedBytes: expected > 0 ? expected : nil
                        ))
                    })
                }
                return task
            }
        } catch {
            throw networkError(error, for: request)
        }
    }

    func downloadWithProgress(
        _ request: URLRequest,
        _ onProgress: @escaping @Sendable (TransferProgress) -> Void
    ) async throws -> (URL, HTTPURLResponse) {
        try await streamToFile(request, using: downloadSession, onProgress: onProgress)
    }

    func flushDownloadConnections() async {
        await downloadSession.flush()
    }
}
