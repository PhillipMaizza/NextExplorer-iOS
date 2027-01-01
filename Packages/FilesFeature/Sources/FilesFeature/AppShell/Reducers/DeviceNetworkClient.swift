import ComposableArchitecture
import Network

enum DeviceNetwork: Equatable, Sendable {
    case connected
    case disconnected

    init(_ path: NWPath) {
        self = path.status == .satisfied ? .connected : .disconnected
    }
}

struct DeviceNetworkClient: Sendable {
    var updates: @Sendable () -> AsyncStream<DeviceNetwork>
}

extension DeviceNetworkClient: DependencyKey {
    static let liveValue = DeviceNetworkClient {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { continuation.yield(DeviceNetwork($0)) }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: DispatchQueue(label: "DeviceNetworkClient"))
        }
    }

    static let testValue = DeviceNetworkClient { AsyncStream { _ in } }
    static let previewValue = testValue
}

extension DeviceNetworkClient {
    static func fixed(_ network: DeviceNetwork) -> DeviceNetworkClient {
        DeviceNetworkClient {
            AsyncStream { continuation in
                continuation.yield(network)
            }
        }
    }
}

extension DependencyValues {
    var deviceNetwork: DeviceNetworkClient {
        get { self[DeviceNetworkClient.self] }
        set { self[DeviceNetworkClient.self] = newValue }
    }
}
