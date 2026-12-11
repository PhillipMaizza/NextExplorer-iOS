import ComposableArchitecture
import CoreModels
import Foundation
import Localization

extension MainTabFeature {
    func reduceOfflineAndDeviceSave(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .downloadQueue(.delegate(.queueFinished(summary))):
            return Self.finishDeviceSave(summary, state: &state)
        case .tabSelected(.downloads), .offline(.prepared), .offline(.completed),
             .offline(.waitingForNetwork), .offline(.failed),
             .offline(.unpinFinished):
            if case .offline(.completed) = action,
               state.selectedTab != .downloads,
               state.offlineProgress.filesDone > 0
            {
                state.hasUnseenOfflineFiles = true
            }
            return .send(.offlineManage(.onAppear))
        case .offlineManage(.delegate(.changed)):
            return .merge(
                .send(.offline(.pinnedRootsRemoved)),
                .send(.browse(.offlineAvailabilityChanged)),
                .send(.sharedBrowse(.offlineAvailabilityChanged)),
                .send(.favorites(.stack(.offlineAvailabilityRequested))),
                .send(.favorites(.offlineAvailabilityChanged)),
                .send(.downloads(.stack(.offlineAvailabilityRequested)))
            )
        case let .browse(.delegate(.offlinePinRequested(items))),
             let .sharedBrowse(.delegate(.offlinePinRequested(items))),
             let .favorites(.delegate(.offlinePinRequested(items))),
             let .downloads(.delegate(.offlinePinRequested(items))):
            return .send(.offline(.startDownload(items)))
        case let .browse(.delegate(.offlineUnpinRequested(path))),
             let .sharedBrowse(.delegate(.offlineUnpinRequested(path))),
             let .favorites(.delegate(.offlineUnpinRequested(path))),
             let .downloads(.delegate(.offlineUnpinRequested(path))):
            return .send(.offline(.unpinTapped(path: path)))
        default:
            return reduceDeviceExport(&state, action)
        }
    }

    func reduceDeviceExport(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .deviceExportFinished(didSave):
            let staged = state.pendingExportURLs
            state.pendingExportURLs = []
            deviceSaver.discard(staged)
            if didSave {
                state.downloadToast = L10n.DownloadQueue.savedToDevice
            }
            return .none
        case .deviceShareFinished:
            deviceSaver.discard(state.pendingShare?.urls ?? [])
            state.pendingShare = nil
            return .none
        default:
            return .none
        }
    }
}
