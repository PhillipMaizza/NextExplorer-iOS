import ComposableArchitecture
import CoreModels
import Foundation
import NetworkClient

@Reducer
public struct SessionLifecycleFeature {
    @ObservableState
    public struct State: Equatable {
        public let certificateOrigin: ClientCertificateOrigin?
        public var lastActiveSync: Date?

        public init(serverURL: URL) {
            certificateOrigin = ClientCertificateOrigin(url: serverURL)
        }
    }

    public enum Action: Sendable {
        case task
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
                        var isPreviouslyOnline = true
                        for await online in connectivity.events() {
                            defer { isPreviouslyOnline = online }
                            if online, !isPreviouslyOnline {
                                await send(.delegate(.connectivityRestored))
                            }
                        }
                    }
                    .cancellable(id: CancelID.connectivity, cancelInFlight: true)
                )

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
