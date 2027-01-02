import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization

@Reducer
public struct VersionsFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        var histories: [FileItem.ID: FileVersionHistory] = [:]
        var isServerEnabled = false
        var failedLoads: Set<FileItem.ID> = []
        var runningChanges: Set<VersionChange> = []
        var revealRequest: FileItem.ID?
        var dialog: VersionsDialog?
        @Presents var replacePicker: DestinationPickerFeature.State?
        var notice: VersionsNotice?
        #if os(iOS)
            var sharedDownload: KeptFilesShare?
            var openingVersionID: FileVersion.ID?
            var viewedVersion: ViewedVersion?
        #endif
        var serverURL: URL?
        var account: String?
        var featuresServerURL: URL?
        var item: FileItem?

        var history: FileVersionHistory? {
            item.flatMap { histories[$0.id] }
        }

        func history(for item: FileItem) -> FileVersionHistory? {
            histories[item.id]
        }

        func menuPhase(for item: FileItem) -> VersionsMenuPhase {
            guard !item.isDirectory, isServerEnabled else { return .hidden }
            guard let history = histories[item.id]
            else { return item.id == self.item?.id && !failedLoads.contains(item.id)
                ? .loading
                : .unloaded
            }
            return history.rights.canSee ? .loaded(history) : .hidden
        }

        var canViewText: Bool {
            item.map { EditableTextFiles.isEditable(name: $0.name) } ?? false
        }

        func downloadName(of version: FileVersion, target: FileItem?) -> String? {
            (target ?? item).map { VersionFormat.copyName(for: $0.name, version: version) }
        }

        var versionToRestore: FileVersion? {
            if case let .restore(version, _) = dialog {
                version
            } else {
                nil
            }
        }

        var restoreTarget: FileItem? {
            if case let .restore(_, target) = dialog {
                target
            } else {
                nil
            }
        }

        var versionToDelete: FileVersion? {
            if case let .delete(version) = dialog {
                version
            } else {
                nil
            }
        }

        var versionToRename: FileVersion? {
            if case let .rename(version, _) = dialog {
                version
            } else {
                nil
            }
        }

        var renameDraft: String {
            if case let .rename(_, draft) = dialog {
                draft
            } else {
                ""
            }
        }

        var textPreview: VersionTextPreview? {
            if case let .text(preview) = dialog {
                preview
            } else {
                nil
            }
        }

        var replacement: VersionReplacement? {
            if case let .replace(replacement) = dialog {
                replacement
            } else {
                nil
            }
        }

        var isConfirmingDeleteAll: Bool {
            dialog?.kind == .deleteAll
        }
    }

    public enum Action: Equatable, Sendable {
        case loadRequested(item: FileItem, serverURL: URL, account: String, settle: Duration = .zero)
        case featuresLoaded(serverURL: URL, isVersionsEnabled: Bool)
        case historyLoaded(FileVersionHistory, fileID: FileItem.ID, serverURL: URL, account: String)
        case historyFailed(fileID: FileItem.ID, serverURL: URL, account: String)
        case revealRequested(FileItem.ID)
        case revealHandled

        case restoreButtonTapped(FileVersion, of: FileItem? = nil)
        case restoreConfirmed(FileVersion)
        case renameButtonTapped(FileVersion)
        case renameDraftChanged(String)
        case renameConfirmed(FileVersion, label: String)
        case deleteButtonTapped(FileVersion)
        case deleteConfirmed(FileVersion)
        case deleteAllButtonTapped
        case deleteAllConfirmed
        case pinToggled(FileVersion)
        case saveCopyButtonTapped(FileVersion, of: FileItem? = nil)
        case viewTextButtonTapped(FileVersion)
        case textLoaded(VersionTextPreview, fileID: FileItem.ID)
        case textFailed(String, fileID: FileItem.ID)
        case replaceButtonTapped(FileVersion)
        case replacePicker(PresentationAction<DestinationPickerFeature.Action>)
        case replaceConfirmed(VersionReplacement)
        case downloadDestinationChosen(FileVersion, of: FileItem?, URL)
        #if os(iOS)
            case downloadButtonTapped(FileVersion, of: FileItem? = nil)
            case downloadReady(URL)
            case shareFinished
            case versionTapped(FileVersion)
            case versionOpened(ViewedVersion)
            case viewedVersionClosed
            case viewedVersionRestoreTapped
            case restorePrompted(FileVersion)
        #endif
        case dialogDismissed(VersionsDialog.Kind)
        case noticeDismissed

        case changeRefreshed(
            FileVersionHistory?,
            fileID: FileItem.ID,
            serverURL: URL,
            account: String
        )
        case changeEnded(VersionChange)
        case changeSucceeded(String, fileID: FileItem.ID, isFromMenu: Bool)
        case changeFailed(String, fileID: FileItem.ID, isFromMenu: Bool)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case filesChanged
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.uuid) var uuid

    static let textCharacterLimit = 200_000

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceVersions)
            .ifLet(\.$replacePicker, action: \.replacePicker) {
                DestinationPickerFeature()
            }
    }
}
