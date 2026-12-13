import SwiftUI

public enum DeviceNetwork: Equatable, Sendable {
    case connected
    case disconnected

    public init(isOnline: Bool) {
        self = isOnline ? .connected : .disconnected
    }
}

public extension EnvironmentValues {
    @Entry var deviceNetwork: DeviceNetwork = .connected
}
