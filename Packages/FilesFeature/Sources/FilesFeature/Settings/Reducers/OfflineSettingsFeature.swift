import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

@Reducer
public struct OfflineSettingsFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var offlineSize: Int64
        var removeOfflinePhase: ConfirmPhase
        @Presents var offlineSelection: OfflineSelectionFeature.State?
        @Presents var offlineManage: OfflineManageFeature.State?
    }

    public enum Action: Equatable, Sendable {
        case appeared
        case offlineDownloadButtonTapped
        case offlineSelection(PresentationAction<OfflineSelectionFeature.Action>)
        case offlineManageButtonTapped
        case offlineManage(PresentationAction<OfflineManageFeature.Action>)
        case cancelOfflineDownloadTapped
        case openDownloadQueueTapped
        case resyncOfflineTapped
        case removeOfflineTapped
        case removeOfflineCancelled
        case removeOfflineConfirmed
        case refreshOfflineSize
        case offlineSizeResponse(Int64)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case startOfflineDownload([FileItem])
            case cancelOfflineDownload
            case openDownloadQueue
            case resyncOffline
            case removeOfflineFiles
            case offlineRootsRemoved
        }
    }

    @Dependency(\.offlineFileStore) var offlineFileStore

    enum CancelID: Hashable { case offlineSize }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceOffline)
            .ifLet(\.$offlineSelection, action: \.offlineSelection) {
                OfflineSelectionFeature()
            }
            .ifLet(\.$offlineManage, action: \.offlineManage) {
                OfflineManageFeature()
            }
    }

    private func load() -> Effect<Action> {
        let offlineFileStore = offlineFileStore
        return .run { send in
            await send(.offlineSizeResponse(offlineFileStore.totalSizeBytes()))
        }
    }

    func reduceSize(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .refreshOfflineSize:
            return load().cancellable(id: CancelID.offlineSize, cancelInFlight: true)

        case let .offlineSizeResponse(size):
            state.offlineSize = size
            return .none

        case .appeared, .offlineDownloadButtonTapped, .offlineSelection, .offlineManageButtonTapped, .offlineManage,
             .cancelOfflineDownloadTapped, .openDownloadQueueTapped, .resyncOfflineTapped, .removeOfflineTapped,
             .removeOfflineCancelled, .removeOfflineConfirmed, .delegate:
            return .none
        }
    }

    func reduceOffline(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .appeared:
            return load()

        case .offlineDownloadButtonTapped:
            state.offlineSelection = OfflineSelectionFeature.State(serverURL: state.serverURL)
            return .none

        case let .offlineSelection(.presented(.delegate(.confirmed(items)))):
            state.offlineSelection = nil
            return .send(.delegate(.startOfflineDownload(items)))

        case .offlineSelection(.presented(.delegate(.cancelled))):
            state.offlineSelection = nil
            return .none

        case .offlineManageButtonTapped:
            state.offlineManage = OfflineManageFeature.State()
            return .none

        case .offlineManage(.presented(.delegate(.changed))):
            return .merge(.send(.refreshOfflineSize), .send(.delegate(.offlineRootsRemoved)))

        case .cancelOfflineDownloadTapped:
            return .send(.delegate(.cancelOfflineDownload))

        case .openDownloadQueueTapped:
            return .send(.delegate(.openDownloadQueue))

        case .resyncOfflineTapped:
            return .send(.delegate(.resyncOffline))

        case .removeOfflineTapped:
            state.removeOfflinePhase = .confirming
            return .none

        case .removeOfflineCancelled:
            state.removeOfflinePhase = .idle
            return .none

        case .removeOfflineConfirmed:
            state.removeOfflinePhase = .idle
            state.offlineSize = 0
            return .send(.delegate(.removeOfflineFiles))

        default:
            return reduceSize(&state, action)
        }
    }
}

extension SettingsFeature.State {
    var offlineContext: OfflineSettingsFeature.State {
        get {
            OfflineSettingsFeature.State(
                serverURL: serverURL,
                offlineSize: offlineSize,
                removeOfflinePhase: removeOfflinePhase,
                offlineSelection: offlineSelection,
                offlineManage: offlineManage
            )
        }
        set {
            offlineSize = newValue.offlineSize
            removeOfflinePhase = newValue.removeOfflinePhase
            offlineSelection = newValue.offlineSelection
            offlineManage = newValue.offlineManage
        }
    }
}
