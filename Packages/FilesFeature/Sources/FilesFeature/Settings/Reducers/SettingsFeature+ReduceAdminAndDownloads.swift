import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature {
    func reduceAdminPaneLeftAndOfflineDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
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

        case let .offline(.delegate(.startOfflineDownload(items))):
            return .send(.delegate(.startOfflineDownload(items)))

        case .offline(.delegate(.cancelOfflineDownload)):
            return .send(.delegate(.cancelOfflineDownload))

        case .offline(.delegate(.openDownloadQueue)):
            return .send(.delegate(.openDownloadQueue))

        case .offline(.delegate(.resyncOffline)):
            return .send(.delegate(.resyncOffline))

        case .offline(.delegate(.removeOfflineFiles)):
            return .send(.delegate(.removeOfflineFiles))

        case .offline(.delegate(.offlineRootsRemoved)):
            return .send(.delegate(.offlineRootsRemoved))

        case .offline:
            return .none

        default:
            return reduceTipJarButtonAndPagesChanged(&state, action)
        }
    }

    func reduceTipJarButtonAndPagesChanged(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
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

        default:
            return reduceOnAppear(&state, action)
        }
    }
}
