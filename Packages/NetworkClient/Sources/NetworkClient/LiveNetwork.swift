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

    func streamToFile(
        _ request: URLRequest, using downloadSession: ReplaceableSession
    ) async throws -> (URL, HTTPURLResponse) {
        let temporaryURL: URL
        let response: URLResponse
        do {
            (temporaryURL, response) = try await downloadSession.current.download(for: request)
        } catch {
            throw NetworkError.from(error, url: request.url, certificates: certificates, trustedServers: trustedServers)
        }
        return try finishDownload(request, temporaryURL: temporaryURL, response: response)
    }

    func sendInMemory(
        _ request: URLRequest, using inMemorySession: ReplaceableSession
    ) async throws -> (Data, HTTPURLResponse) {
        let temporaryURL: URL
        let response: URLResponse
        do {
            (temporaryURL, response) = try await inMemorySession.current.download(for: request)
        } catch {
            throw NetworkError.from(
                error,
                url: request.url,
                isMutation: NetworkClient.isMutation(request),
                certificates: certificates,
                trustedServers: trustedServers
            )
        }
        defer { try? FileManager.default.removeItem(at: temporaryURL) }
        let httpResponse = try accepted(response, body: NetworkClient.prefix(of: temporaryURL), for: request)
        let byteCount = (try? temporaryURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard byteCount <= maxInMemoryResponseBytes else {
            throw NetworkError.responseTooLarge
        }
        do {
            return try (Data(contentsOf: temporaryURL), httpResponse)
        } catch {
            throw NetworkError.transport(error.localizedDescription)
        }
    }

    func sendLines(
        _ request: URLRequest, onLine: @escaping @Sendable (Data) -> Void
    ) async throws -> (Data, HTTPURLResponse) {
        let holder = DownloadTaskHolder()
        let body: Data
        let response: URLResponse?
        do {
            (body, response) = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    let task = session.current.dataTask(with: request)
                    task.delegate = LineStreamDelegate(maxBytes: maxInMemoryResponseBytes, onLine: onLine) {
                        continuation.resume(with: $0)
                    }
                    if holder.store(task) {
                        task.resume()
                    } else {
                        task.cancel()
                    }
                }
            } onCancel: {
                holder.cancel()
            }
        } catch let error as NetworkError {
            throw error
        } catch {
            throw NetworkError.from(
                error,
                url: request.url,
                isMutation: NetworkClient.isMutation(request),
                certificates: certificates,
                trustedServers: trustedServers
            )
        }
        return try (body, accepted(response, body: body, for: request))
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
        let response: URLResponse
        do {
            (data, response) = try await session.current.upload(
                for: request,
                fromFile: bodyFileURL,
                delegate: UploadProgressDelegate(onProgress: onProgress)
            )
        } catch {
            throw NetworkError.from(
                error,
                url: request.url,
                isMutation: true,
                certificates: certificates,
                trustedServers: trustedServers
            )
        }
        return try (data, accepted(response, body: data, for: request))
    }

    func downloadWithProgress(
        _ request: URLRequest,
        _ onProgress: @escaping @Sendable (TransferProgress) -> Void
    ) async throws -> (URL, HTTPURLResponse) {
        let holder = DownloadTaskHolder()
        let observationBox = ProgressObservationBox()
        let throttle = ProgressThrottle(onProgress: onProgress)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<
                (URL, HTTPURLResponse),
                any Error
            >) in
                startProgressDownload(request, holder: holder, observationBox: observationBox, throttle: throttle) {
                    continuation.resume(with: $0)
                }
            }
        } onCancel: {
            holder.cancel()
        }
    }

    private func startProgressDownload(
        _ request: URLRequest,
        holder: DownloadTaskHolder,
        observationBox: ProgressObservationBox,
        throttle: ProgressThrottle,
        completion: @escaping @Sendable (Result<(URL, HTTPURLResponse), any Error>) -> Void
    ) {
        let task = downloadSession.current
            .downloadTask(with: request) { temporaryURL, response, error in
                observationBox.invalidate()
                if let error {
                    completion(.failure(NetworkError.from(
                        error,
                        url: request.url,
                        certificates: certificates,
                        trustedServers: trustedServers
                    )))
                    return
                }
                guard let temporaryURL else {
                    completion(.failure(NetworkError.invalidResponse))
                    return
                }
                completion(Result {
                    try finishDownload(request, temporaryURL: temporaryURL, response: response)
                })
            }
        let observation = task.observe(\.countOfBytesReceived, options: [.new]) { task, _ in
            let expected = task.countOfBytesExpectedToReceive
            throttle.report(TransferProgress(
                receivedBytes: task.countOfBytesReceived,
                expectedBytes: expected > 0 ? expected : nil
            ))
        }
        observationBox.set(observation)
        if holder.store(task) {
            task.resume()
        } else {
            observationBox.invalidate()
            task.cancel()
        }
    }

    func flushDownloadConnections() async {
        await withCheckedContinuation { continuation in
            downloadSession.current.flush { continuation.resume() }
        }
    }
}
