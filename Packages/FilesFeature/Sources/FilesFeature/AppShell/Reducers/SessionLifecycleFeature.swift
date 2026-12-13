import ComposableArchitecture
import CoreModels
import FilesSupport
import Foundation
import NetworkClient

@Reducer
public struct SessionLifecycleFeature {
    @ObservableState
    public struct State: Equatable {
        public let certificateOrigin: ClientCertificateOrigin?
        public var lastActiveSync: Date?
        var network = DeviceNetwork.connected

        public init(serverURL: URL) {
            certificateOrigin = ClientCertificateOrigin(url: serverURL)
        }
    }

    public enum Action: Sendable {
        case task
        case connectivityChanged(isOnline: Bool)
        case sceneBecameActive
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case becameActive
            case connectivityRestored
        }
    }

    @Dependency(\.connectivity) var connectivity
    @Dependency(\.clientCertificateClient) var clientCertificateClient
    @Dependency(\.date) var date

    enum CancelID { case connectivity }

    static let macActiveSyncInterval: TimeInterval = 30

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                state.network = .connected
                let connectivity = connectivity
                let clientCertificateClient = clientCertificateClient
                let certificateOrigin = state.certificateOrigin
                return .merge(
                    .run { _ in
                        if let certificateOrigin {
                            _ = await clientCertificateClient.summary(certificateOrigin)
                        }
                    },
                    .run { send in
                        for await online in connectivity.events() {
                            await send(.connectivityChanged(isOnline: online))
                        }
                    }
                    .cancellable(id: CancelID.connectivity, cancelInFlight: true)
                )

            case let .connectivityChanged(isOnline):
                let wasOffline = state.network == .disconnected
                state.network = DeviceNetwork(isOnline: isOnline)
                return isOnline && wasOffline ? .send(.delegate(.connectivityRestored)) : .none

            case .sceneBecameActive:
                let now = date.now
                guard let last = state.lastActiveSync else {
                    state.lastActiveSync = now
                    return .none
                }
                #if os(macOS)
                    if now.timeIntervalSince(last) < Self.macActiveSyncInterval {
                        return .none
                    }
                #endif
                state.lastActiveSync = now
                return .send(.delegate(.becameActive))

            case .delegate:
                return .none
            }
        }
    }
}
