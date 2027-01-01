import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

@Reducer
public struct ServerInfoFeature {
    public struct State: Equatable {
        var serverURL: URL
        var features: ServerFeatures?
        var serverUsage: IdentifiedArrayOf<SettingsFeature.VolumeUsage>
        @Shared(.inMemory(Branding.sharedKey)) var branding = Branding()
    }

    public enum Action: Equatable, Sendable {
        case appeared
        case brandingResponse(Result<Branding, FilesClientError>)
        case serverFeaturesResponse(ServerFeatures)
        case volumesResponse([Volume])
        case serverUsageResponse(path: String, Result<StorageUsage, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient

    enum CancelID: Hashable { case serverUsage, volumeUsage }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceServerInfo)
    }

    private func load(_ state: State) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .merge(
            .run { send in
                try await send(.brandingResponse(apiResult { try await filesClient.fetchBranding(serverURL) }))
            },
            .run { send in
                guard let features = try? await filesClient.serverFeatures(serverURL) else { return }
                await send(.serverFeaturesResponse(features))
            }
        )
    }

    func reduceServerInfo(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .appeared:
            return load(state)

        case let .brandingResponse(.success(branding)):
            state.$branding.withLock { $0 = branding }
            return .none

        case .brandingResponse(.failure):
            return .none

        case let .serverFeaturesResponse(features):
            state.features = features
            guard features.isVolumeUsageEnabled else { return .none }
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                guard let volumes = try? await filesClient.volumes(serverURL) else { return }
                await send(.volumesResponse(volumes))
            }
            .cancellable(id: CancelID.serverUsage, cancelInFlight: true)

        case let .volumesResponse(volumes):
            state.serverUsage = IdentifiedArrayOf.firstWins(volumes.map {
                SettingsFeature.VolumeUsage(volume: $0, usage: nil)
            })
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .merge(volumes.map { volume in
                .run { send in
                    try await send(.serverUsageResponse(
                        path: volume.path,
                        apiResult { try await filesClient.fetchUsage(serverURL, volume.path) }
                    ))
                }
            })
            .cancellable(id: CancelID.volumeUsage, cancelInFlight: false)

        case let .serverUsageResponse(path, .success(usage)):
            state.serverUsage[id: path]?.usage = usage
            return .none

        case .serverUsageResponse(_, .failure):
            return .none
        }
    }
}

extension SettingsFeature.State {
    var serverInfoContext: ServerInfoFeature.State {
        get {
            ServerInfoFeature.State(serverURL: serverURL, features: features, serverUsage: serverUsage)
        }
        set {
            features = newValue.features
            serverUsage = newValue.serverUsage
        }
    }
}
