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
        case let .downloads(.delegate(.pinnedSelectionRemovalConfirmed(paths))):
            return .send(.offlineManage(.selectionRemoved(paths: paths)))
        default:
            return .none
        }
    }
}
