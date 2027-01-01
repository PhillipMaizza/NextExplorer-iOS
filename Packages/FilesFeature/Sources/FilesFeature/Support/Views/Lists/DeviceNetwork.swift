import SwiftUI

enum DeviceNetwork: Equatable, Sendable {
    case connected
    case disconnected

    init(isOnline: Bool) {
        self = isOnline ? .connected : .disconnected
    }
}

extension EnvironmentValues {
    @Entry var deviceNetwork: DeviceNetwork = .connected
}
