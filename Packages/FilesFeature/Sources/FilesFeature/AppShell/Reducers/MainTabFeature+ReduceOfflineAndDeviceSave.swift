import ComposableArchitecture
import CoreModels
import FilesSettings
import Foundation
import Localization

extension MainTabFeature {
    func reduceOfflineAndDeviceSave(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .tabSelected(.downloads):
            return .send(.offlineManage(.onAppear))
        case let .offline(.delegate(.runChanged(change))):
            if change == .completed,
               state.selectedTab != .downloads,
               state.offlineProgress.filesDone > 0
            {
                state.unseenOfflineFiles += state.offlineProgress.filesDone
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
            return .send(.offline(.unpinButtonTapped(path: path)))
        case let .downloads(.delegate(.pinnedSelectionRemovalConfirmed(paths))):
            return .send(.offlineManage(.selectionRemoved(paths: paths)))
        default:
            return .none
        }
    }
}
