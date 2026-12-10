import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature {
    func reduceAdminPaneLeftAndOfflineDownloadButtonTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .adminPaneLeft(pane):
            switch pane {
            case .server: state.serverDetails = nil
            case .users: state.userManagement = nil
            case .thumbnails: state.thumbnailSettings = nil
            case .accessRules: state.accessRules = nil
            case .uploads: state.uploadSettings = nil
            case .searchIndex: state.searchIndexSettings = nil
            case .folderSize: state.folderSizeSettings = nil
            case .ffmpeg: state.ffmpegSettings = nil
            case .activity: state.activityLog = nil
            case .trash: state.trashSettings = nil
            case .versions: state.versionedFiles = nil
            case .serverTools: state.serverTools = nil
            }
            return .none

        case .offlineDownloadButtonTapped:
            state.offlineSelection = OfflineSelectionFeature.State(serverURL: state.serverURL)
            return .none

        case let .offlineSelection(.presented(.delegate(.confirmed(items)))):
            state.offlineSelection = nil
            return .send(.delegate(.startOfflineDownload(items)))

        case .offlineSelection(.presented(.delegate(.cancelled))):
            state.offlineSelection = nil
            return .none

        case .offlineSelection:
            return .none

        case .offlineManageButtonTapped:
            state.offlineManage = OfflineManageFeature.State()
            return .none

        case .offlineManage(.presented(.delegate(.changed))):
            return .merge(.send(.refreshOfflineSize), .send(.delegate(.offlineRootsRemoved)))

        case .offlineManage:
            return .none

        default:
            return reduceCancelOfflineDownloadTappedAndOpenDownloadQueueTapped(&state, action)
        }
    }

    func reduceCancelOfflineDownloadTappedAndOpenDownloadQueueTapped(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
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

        case .refreshOfflineSize:
            let offlineFileStore = offlineFileStore
            return .run { send in
                await send(.offlineSizeResponse(offlineFileStore.totalSizeBytes()))
            }
            .cancellable(id: CancelID.offlineSize, cancelInFlight: true)

        case let .offlineSizeResponse(size):
            state.offlineSize = size
            return .none

        case .tipJarButtonTapped:
            state.tipJar = TipJarFeature.State()
            return .none

        case let .pagesChanged(pages):
            state.pages = pages
            return .none

        default:
            return reduceTipJar(&state, action)
        }
    }

    func reduceTipJar(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .tipJar(.presented(.delegate(.tipped))), .tipThanked:
            state.tipJar = nil
            state.tipToast = L10n.TipJar.toastThanks
            return .none

        case .tipJar:
            return .none

        case .clientCertificateButtonTapped:
            guard let origin = ClientCertificateOrigin(url: state.serverURL) else { return .none }
            state.clientCertificate = ClientCertificateFeature.State(
                origin: origin,
                status: state.clientCertificateStatus
            )
            return .none

        case let .clientCertificateStatusLoaded(summary):
            state.clientCertificateStatus = summary.map(ClientCertificateFeature.Status.installed) ?? .empty
            return .none

        case let .clientCertificate(.presented(.delegate(.installed(summary)))):
            state.clientCertificateStatus = .installed(summary)
            return .none

        case .clientCertificate(.presented(.delegate(.removed))):
            state.clientCertificateStatus = .empty
            return .none

        case .clientCertificate, .uploadDefaults:
            return .none

        case .tipToastShown:
            state.tipToast = nil
            return .none

        case let .brandingResponse(.success(branding)):
            state.$branding.withLock { $0 = branding }
            return .none

        case .brandingResponse(.failure):
            return .none

        default:
            return reduceServerFeaturesResponseAndVolumesResponse(&state, action)
        }
    }
}
