import Network
import SwiftUI

enum DeviceNetwork: Equatable, Sendable {
    case connected
    case disconnected

    init(_ path: NWPath) {
        self = path.status == .satisfied ? .connected : .disconnected
    }
}

extension EnvironmentValues {
    @Entry var deviceNetwork: DeviceNetwork = .connected
}

private struct DeviceNetworkMonitor: ViewModifier {
    @State private var network: DeviceNetwork = .connected

    func body(content: Content) -> some View {
        content
            .environment(\.deviceNetwork, network)
            .task {
                for await path in NWPathMonitor() {
                    network = DeviceNetwork(path)
                }
            }
    }
}

extension View {
    func monitorsDeviceNetwork() -> some View {
        modifier(DeviceNetworkMonitor())
    }
}
