import ComposableArchitecture
import SwiftUI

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
