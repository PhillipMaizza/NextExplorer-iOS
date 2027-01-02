import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import NXTFoundation

/// The trash and file versions, for an administrator: whether deleting goes to the trash, how long
/// it keeps things and how much of a volume it may hold, how earlier versions of files are thinned
/// out, and per volume what is held, what the last maintenance did and whether the books agree
/// with the disk. Mirrors the web client's `SettingsTrash.vue`.
@Reducer
public struct TrashSettingsFeature {
    enum Operation: Sendable {
        case verifying, maintaining
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        var loadedTrash: TrashSettings?
        var loadedVersions: VersionsSettings?
        var trashDraft = TrashDraft()
        var versionsDraft = VersionsDraft()
        public var phase: SettingsFormPhase = .idle
        public var errorMessage: String?
        public var zones: [TrashZone] = []
        var zonesPhase: DataPhase = .idle
        var zonesError: String?

        public var latestMaintenanceZone: TrashZone? {
            zones
                .compactMap { zone in zone.lastPass?.at.flatMap(ServerTimestamp.date(from:)).map { (zone, $0) } }
                .max { $0.1 < $1.1 }?
                .0
        }

        var verification: [TrashVerification]?
        var running: Set<Operation> = []
        var isVerifying: Bool {
            running.contains(.verifying)
        }

        public var isMaintaining: Bool {
            running.contains(.maintaining)
        }

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        var isTrashDirty: Bool {
            guard let loadedTrash else { return false }
            return trashDraft != TrashDraft(loadedTrash)
        }

        var isVersionsDirty: Bool {
            guard let loadedVersions else { return false }
            return versionsDraft != VersionsDraft(loadedVersions)
        }

        public var isDirty: Bool {
            isTrashDirty || isVersionsDirty
        }

        /// A form that was not touched cannot be wrong, so only a changed one is checked.
        var isTrashInvalid: Bool {
            isTrashDirty && trashDraft.parsed == nil
        }

        var isVersionsInvalid: Bool {
            isVersionsDirty && versionsDraft.parsed == nil
        }

        public var isSaveEnabled: Bool {
            isDirty && !isTrashInvalid && !isVersionsInvalid && !isSaving
        }

        var totalViolations: Int {
            (verification ?? []).reduce(0) { $0 + $1.violationCount }
        }

        var zonesByUrgency: [TrashZone] {
            zones.filter { !$0.isAvailable } + zones.filter(\.isAvailable)
        }

        func violations(in zone: TrashZone) -> [TrashVerification.Violation] {
            verification?.first { $0.zoneID == zone.id }?.violations ?? []
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case settingsResponse(Result<SystemSettings, FilesClientError>)
        case zonesResponse(Result<[TrashZone], FilesClientError>)
        case trashEnabledChanged(Bool)
        case retentionChanged(String)
        case maxPercentChanged(String)
        case maxSizeChanged(String)
        case versionsEnabledChanged(Bool)
        case versionFieldChanged(VersionField, String)
        case discardButtonTapped
        case saveButtonTapped
        case saveResponse(Result<SavedSettings, FilesClientError>)
        case verifyButtonTapped
        case verifyResponse(Result<[TrashVerification], FilesClientError>)
        case maintenanceButtonTapped
        case maintenanceResponse(Result<Bool, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case saved
        }
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case settings, zones, save, verify, maintenance }

    init() {}

    private func loadZones(_ state: inout State) -> Effect<Action> {
        state.zonesPhase.beginReload()
        state.zonesError = nil
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .api(
            cancelID: CancelID.zones,
            operation: {
                async let zones = filesClient.fetchTrashZones(serverURL)
                let names = await ZoneOwners.names(filesClient, serverURL)
                return try await zones.map { zone in
                    var zone = zone
                    if zone.kind == .personal {
                        zone.ownerName = names[zone.name]
                    }
                    return zone
                }
            },
            response: { .zonesResponse($0) }
        )
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard !state.isSaving else { return .none }
                state.phase.beginReload()
                state.errorMessage = nil
                let settings = Effect<Action>.loadSettings(
                    filesClient,
                    serverURL: state.serverURL,
                    cancelID: CancelID.settings,
                    response: { .settingsResponse($0) }
                )
                return .merge(settings, loadZones(&state))

            case .settingsResponse(.success) where state.isSaving:
                return .none

            case let .settingsResponse(.success(settings)):
                state.phase = .loaded
                guard let trash = settings.trash, let versions = settings.versions else {
                    state.phase = .unavailable
                    return .none
                }
                if !state.isTrashDirty {
                    state.trashDraft = TrashDraft(trash)
                }
                if !state.isVersionsDirty {
                    state.versionsDraft = VersionsDraft(versions)
                }
                state.loadedTrash = trash
                state.loadedVersions = versions
                return .none

            case let .settingsResponse(.failure(error)):
                if state.loadedTrash == nil {
                    state.phase.loadFailed(error.userMessage)
                } else {
                    state.errorMessage = error.userMessage
                }
                return .none

            case let .zonesResponse(.success(zones)):
                state.zonesPhase = .loaded
                state.zones = zones
                return .none

            case let .zonesResponse(.failure(error)):
                state.zonesPhase = state.zones.isEmpty ? .failed(error.userMessage) : .loaded
                state.zonesError = error.userMessage
                return .none

            case let .trashEnabledChanged(isOn):
                state.trashDraft.isEnabled = isOn
                state.errorMessage = nil
                return .none

            case let .retentionChanged(text):
                state.trashDraft.retentionText = text.filter(\.isASCIIDigit)
                state.errorMessage = nil
                return .none

            case let .maxPercentChanged(text):
                state.trashDraft.maxPercentText = text.filter(\.isASCIIDigit)
                state.errorMessage = nil
                return .none

            case let .maxSizeChanged(text):
                state.trashDraft.maxSizeText = text.filter { $0.isASCIIDigit || $0 == "." || $0 == "," }
                state.errorMessage = nil
                return .none

            case let .versionsEnabledChanged(isOn):
                state.versionsDraft.isEnabled = isOn
                state.errorMessage = nil
                return .none

            case let .versionFieldChanged(field, text):
                let digits = text.filter(\.isASCIIDigit)
                switch field {
                case .keepAllHours: state.versionsDraft.keepAllHoursText = digits
                case .hourlyDays: state.versionsDraft.hourlyDaysText = digits
                case .dailyDays: state.versionsDraft.dailyDaysText = digits
                case .maxPerFile: state.versionsDraft.maxPerFileText = digits
                case .checkpointMinutes: state.versionsDraft.checkpointMinutesText = digits
                }
                state.errorMessage = nil
                return .none

            case .discardButtonTapped:
                if let trash = state.loadedTrash {
                    state.trashDraft = TrashDraft(trash)
                }
                if let versions = state.loadedVersions {
                    state.versionsDraft = VersionsDraft(versions)
                }
                state.errorMessage = nil
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                var patch = SystemSettingsPatch()
                if state.isTrashDirty {
                    patch.trash = state.trashDraft.parsed
                }
                if state.isVersionsDirty {
                    patch.versions = state.versionsDraft.parsed
                }
                state.phase = .saving
                state.errorMessage = nil
                let sentTrash = patch.trash != nil
                let sentVersions = patch.versions != nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                let saveEffect = Effect<Action>.api(
                    cancelID: CancelID.save,
                    operation: { [patch] in
                        let echoed = try await filesClient.updateSystemSettings(serverURL, patch)
                        if sentTrash, echoed.trash == nil {
                            throw FilesClientError.decoding("Settings response carried no trash settings.")
                        }
                        if sentVersions, echoed.versions == nil {
                            throw FilesClientError.decoding("Settings response carried no version settings.")
                        }
                        return SavedSettings(
                            trash: sentTrash ? echoed.trash : nil,
                            versions: sentVersions ? echoed.versions : nil
                        )
                    },
                    response: { .saveResponse($0) }
                )
                return .merge(.cancel(id: CancelID.settings), saveEffect)

            case let .saveResponse(.success(saved)):
                state.phase = .loaded
                if let trash = saved.trash {
                    state.loadedTrash = trash
                    state.trashDraft = TrashDraft(trash)
                }
                if let versions = saved.versions {
                    state.loadedVersions = versions
                    state.versionsDraft = VersionsDraft(versions)
                }
                return .merge(.send(.delegate(.saved)), loadZones(&state))

            case let .saveResponse(.failure(error)):
                state.phase = .loaded
                state.errorMessage = error.userMessage
                return .none

            case .verifyButtonTapped:
                guard !state.isVerifying else { return .none }
                state.running.insert(.verifying)
                state.zonesError = nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .api(
                    cancelID: CancelID.verify,
                    operation: { try await filesClient.verifyTrash(serverURL) },
                    response: { .verifyResponse($0) }
                )

            case let .verifyResponse(.success(results)):
                state.running.remove(.verifying)
                state.verification = results
                return .none

            case let .verifyResponse(.failure(error)):
                state.running.remove(.verifying)
                state.zonesError = error.userMessage
                return .none

            case .maintenanceButtonTapped:
                guard !state.isMaintaining else { return .none }
                state.running.insert(.maintaining)
                state.zonesError = nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .api(
                    cancelID: CancelID.maintenance,
                    operation: {
                        try await filesClient.runTrashMaintenance(serverURL)
                        return true
                    },
                    response: { .maintenanceResponse($0) }
                )

            case .maintenanceResponse(.success):
                state.running.remove(.maintaining)
                state.verification = nil
                return loadZones(&state)

            case let .maintenanceResponse(.failure(error)):
                state.running.remove(.maintaining)
                state.zonesError = error.userMessage
                return .none

            case .delegate:
                return .none
            }
        }
    }
}

extension TrashSettingsFeature.State: ServerSettingsFormState {
    public var hasLoaded: Bool {
        loadedTrash != nil
    }
}
