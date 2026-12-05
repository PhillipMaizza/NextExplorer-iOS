import ComposableArchitecture
import Network
import SwiftUI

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

extension EnvironmentValues {
    @Entry var deviceNetwork: DeviceNetwork = .connected
}

private struct DeviceNetworkMonitor: ViewModifier {
    @Dependency(\.deviceNetwork) private var client
    @State private var network: DeviceNetwork = .connected

    func body(content: Content) -> some View {
        content
            .environment(\.deviceNetwork, network)
            .task {
                for await value in client.updates() {
                    network = value
                }
            }
    }
}

extension View {
    func monitorsDeviceNetwork() -> some View {
        modifier(DeviceNetworkMonitor())
    }
}
