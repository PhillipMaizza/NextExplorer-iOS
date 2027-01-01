import Dependencies
import Foundation

public extension NetworkClient {
    static let mutationRequestTimeout: TimeInterval = 300

    static func markingAsMutation(_ request: URLRequest) -> URLRequest {
        var request = request
        request.timeoutInterval = max(request.timeoutInterval, mutationRequestTimeout)
        return request
    }

    /// True for a request that went through `markingAsMutation`.
    static func isMutation(_ request: URLRequest) -> Bool {
        request.timeoutInterval >= mutationRequestTimeout
    }
}

public extension NetworkClient {
    static let defaultMaxInMemoryResponseBytes = 32 * 1024 * 1024

    static let downloadTemporaryFilePrefix = "download-"

    static func temporaryDownloadName() -> String {
        "\(downloadTemporaryFilePrefix)\(UUID().uuidString)"
    }

    /// The first few kilobytes of a downloaded body, enough to recognize a proxy's error page.
    internal static func prefix(of fileURL: URL) -> Data {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return Data() }
        defer { try? handle.close() }
        return (try? handle.read(upToCount: 4096)) ?? Data()
    }

    static func live(
        trustedServers: TrustedServerStore = .shared,
        trustEvaluator: ServerTrustEvaluating? = nil,
        certificates: ClientCertificateChallengeHandler = .shared,
        cookieStorage: HTTPCookieStorage = .appSession,
        protocolClasses: [AnyClass] = [],
        maxInMemoryResponseBytes: Int = NetworkClient.defaultMaxInMemoryResponseBytes
    ) -> NetworkClient {
        let network = LiveNetwork(
            trustEvaluator: trustEvaluator ?? PinnedServerTrustEvaluator(store: trustedServers),
            certificates: certificates,
            trustedServers: trustedServers,
            cookieStorage: cookieStorage,
            protocolClasses: protocolClasses,
            maxInMemoryResponseBytes: maxInMemoryResponseBytes
        )
        return NetworkClient(
            send: network.send,
            lowPrioritySend: network.lowPrioritySend,
            sendStreamingLines: network.sendLines,
            upload: network.upload,
            download: network.download,
            downloadWithProgress: network.downloadWithProgress,
            lowPriorityDownload: network.lowPriorityDownload,
            flushDownloadConnections: network.flushDownloadConnections
        )
    }
}

extension NetworkClient: DependencyKey {
    public static var liveValue: NetworkClient {
        @Dependency(\.cookieStorage) var cookieStorage
        return .live(cookieStorage: cookieStorage)
    }
}

public extension DependencyValues {
    var networkClient: NetworkClient {
        get { self[NetworkClient.self] }
        set { self[NetworkClient.self] = newValue }
    }
}
