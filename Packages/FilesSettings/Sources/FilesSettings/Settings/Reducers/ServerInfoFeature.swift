import ComposableArchitecture
import CoreModels
import FilesClient
import FilesServerSettings
import FilesSupport
import Foundation
import Localization

struct ReportedFeature: Equatable, Identifiable {
    enum Kind: CaseIterable {
        case office, trash, versions, searchIndex
    }

    let kind: Kind
    let isOn: Bool

    var id: Kind {
        kind
    }
}

@Reducer
public struct ServerInfoFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var features: ServerFeatures?
        var certificate: ServerCertificateFeature.State
        var serverUsage: IdentifiedArrayOf<SettingsFeature.VolumeUsage> = []
        @Shared(.inMemory(Branding.sharedKey)) var branding = Branding()

        init(
            serverURL: URL,
            features: ServerFeatures? = nil,
            serverUsage: IdentifiedArrayOf<SettingsFeature.VolumeUsage> = []
        ) {
            self.serverURL = serverURL
            self.features = features
            self.serverUsage = serverUsage
            certificate = ServerCertificateFeature.State(serverURL: serverURL)
        }

        var isVolumeUsageEnabled: Bool {
            features?.isVolumeUsageEnabled ?? false
        }

        var isOfficeEditorAvailable: Bool {
            !(features?.officeExtensions.isEmpty ?? true)
        }

        var reportedFeatures: [ReportedFeature] {
            guard let features else { return [] }
            let reported = [
                ReportedFeature(kind: .office, isOn: !features.officeExtensions.isEmpty),
                ReportedFeature(kind: .trash, isOn: features.trash?.isEnabled ?? false),
                ReportedFeature(kind: .versions, isOn: features.isVersionsEnabled),
                ReportedFeature(kind: .searchIndex, isOn: features.isSearchIndexEnabled),
            ]
            return reported.filter { feature in
                feature.kind.requirement.map { !missingFeatures.contains($0) } ?? true
            }
        }

        var serverAddress: String {
            serverURL.host(percentEncoded: false) ?? serverURL.absoluteString
        }

        var serverVersion: ServerVersion? {
            features?.serverVersion
        }

        var missingFeatures: [ServerFeatureRequirement] {
            features?.featuresNeedingNewerServer ?? []
        }

        var neededVersion: String {
            missingFeatures.neededVersion
        }

        var availability: ServerAvailability {
            ServerAvailability(address: serverAddress, version: serverVersion?.description, missing: missingFeatures)
        }

        func showsOlderServerDot(on category: SettingsCategory) -> Bool {
            category == .serverInfo && !missingFeatures.isEmpty
        }

        func serverNote(for category: SettingsCategory) -> String? {
            guard let requirement = category.serverRequirement, missingFeatures.contains(requirement) else {
                return nil
            }
            return L10n.Settings.serverNeeds(requirement.neededVersion)
        }
    }

    public enum Action: Equatable, Sendable {
        case appeared
        case brandingResponse(Result<Branding, FilesClientError>)
        case serverFeaturesResponse(ServerFeatures)
        case volumesResponse([Volume])
        case serverUsageResponse(path: String, Result<StorageUsage, FilesClientError>)
        case certificate(ServerCertificateFeature.Action)
    }

    @Dependency(\.filesClient) var filesClient

    enum CancelID: Hashable { case serverUsage, volumeUsage }

    public var body: some ReducerOf<Self> {
        Scope(state: \.certificate, action: \.certificate) {
            ServerCertificateFeature()
        }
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

        default:
            return reduceVolumeUsage(&state, action)
        }
    }

    private func reduceVolumeUsage(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .volumesResponse(volumes):
            let known = state.serverUsage
            state.serverUsage = IdentifiedArrayOf.firstWins(volumes.map { volume in
                SettingsFeature.VolumeUsage(
                    volume: volume,
                    answer: known[id: volume.path]?.usage.map { .measured($0) } ?? .waiting
                )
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
            state.serverUsage[id: path]?.answer = .measured(usage)
            return .none

        case let .serverUsageResponse(path, .failure):
            if state.serverUsage[id: path]?.usage == nil {
                state.serverUsage[id: path]?.answer = .failed
            }
            return .none

        default:
            return .none
        }
    }
}
