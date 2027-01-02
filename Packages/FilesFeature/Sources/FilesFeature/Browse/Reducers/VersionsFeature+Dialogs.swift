import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization
import NXTFoundation

extension VersionsFeature {
    func reduceDialogs(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .restoreButtonTapped(version, target):
            present(.restore(version, target: target), &state)
            return .none

        case let .restoreConfirmed(version):
            guard state.versionToRestore?.id == version.id else { return .none }
            let target = state.restoreTarget
            dismiss(.restore, &state)
            let name = (target ?? state.item)?.name ?? ""
            return perform(
                &state,
                .restore(version.id),
                on: target,
                changesFiles: true,
                success: L10n.FileInfo.versionRestored(name)
            ) { client, serverURL, path, _ in
                try await client.restoreVersion(serverURL, path, version.id)
            }

        default:
            return reduceRenameDialogs(&state, action)
        }
    }

    func reduceRenameDialogs(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .renameButtonTapped(version):
            present(.rename(version, draft: version.label ?? ""), &state)
            return .none

        case let .renameDraftChanged(draft):
            if case let .rename(version, _) = state.dialog {
                state.dialog = .rename(version, draft: FileVersion.cappedLabel(draft))
            }
            return .none

        case let .renameConfirmed(version, label):
            guard state.versionToRename?.id == version.id else { return .none }
            let label = label.trimmed
            dismiss(.rename, &state)
            return perform(&state, .rename(version.id, label: label)) { client, serverURL, path, _ in
                _ = try await client.updateVersion(serverURL, path, version.id, label, nil)
            }

        default:
            return reduceDeleteDialogs(&state, action)
        }
    }

    func reduceDeleteDialogs(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .deleteButtonTapped(version):
            present(.delete(version), &state)
            return .none

        case let .deleteConfirmed(version):
            guard state.versionToDelete?.id == version.id else { return .none }
            dismiss(.delete, &state)
            return perform(
                &state,
                .delete([version.id]),
                failure: L10n.FileInfo.versionDeleteFailed(version.label ?? VersionFormat.date(version.modifiedAt))
            ) { client, serverURL, path, _ in
                try await client.deleteVersions(serverURL, path, [version.id])
            }

        default:
            return reduceTextAndDeletion(&state, action)
        }
    }

    func reduceTextAndDeletion(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deleteAllButtonTapped:
            guard let versions = state.history?.versions, !versions.isEmpty else { return .none }
            present(.deleteAll(versions.map(\.id)), &state)
            return .none

        case .deleteAllConfirmed:
            guard case let .deleteAll(ids) = state.dialog else { return .none }
            dismiss(.deleteAll, &state)
            return perform(&state, .delete(ids)) { client, serverURL, path, _ in
                try await client.deleteVersions(serverURL, path, ids)
            }

        case let .viewTextButtonTapped(version):
            return viewText(&state, version)

        case let .textLoaded(preview, fileID):
            guard state.item?.id == fileID else { return .none }
            present(.text(preview), &state)
            return .none

        case let .textFailed(message, fileID):
            guard state.item?.id == fileID else { return .none }
            state.notice = state.notice.next(.failure, message)
            return .none

        case .noticeDismissed:
            state.notice = nil
            return .none

        case let .dialogDismissed(kind):
            dismiss(kind, &state)
            return .none

        default:
            return reduceReplacement(&state, action)
        }
    }

    func reduceReplacement(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .replaceButtonTapped(version):
            guard let serverURL = state.serverURL, let item = state.item else { return .none }
            present(.picking(version), &state)
            state.replacePicker = DestinationPickerFeature.State(serverURL: serverURL, replacing: item)
            return .none

        case let .replacePicker(.presented(.delegate(delegate))):
            pickerFinished(&state, delegate)
            return .none

        case .replacePicker(.dismiss):
            dismiss(.picking, &state)
            return .none

        case .replacePicker:
            return .none

        case let .replaceConfirmed(replacement):
            guard state.replacement == replacement else { return .none }
            dismiss(.replace, &state)
            let name = (replacement.targetPath as NSString).lastPathComponent
            return perform(
                &state,
                .replace(replacement.version.id, target: replacement.targetPath),
                changesFiles: true,
                success: L10n.FileInfo.versionReplaced(name)
            ) { client, serverURL, path, _ in
                try await client.replaceWithVersion(serverURL, path, replacement.version.id, replacement.targetPath)
            }

        default:
            return reduceVersionDownloads(&state, action)
        }
    }

    func reduceVersionDownloads(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        #if os(iOS)
            case let .downloadButtonTapped(version, target):
                return download(&state, version, of: target)

            case let .downloadReady(url):
                state.sharedDownload = KeptFilesShare(urls: [url])
                return .none

            case .shareFinished:
                let url = state.sharedDownload?.urls.first
                state.sharedDownload = nil
                return removeTemporaryCopy(url)
        #endif

        default:
            return reduceViewedVersion(&state, action)
        }
    }

    func reduceViewedVersion(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        #if os(iOS)
            case let .versionTapped(version):
                guard state.openingVersionID == nil, version.isAvailable != false,
                      let destination = temporaryCopy(of: version, target: nil, in: state) else { return .none }
                state.openingVersionID = version.id
                return perform(&state, failure: L10n.Archive.openFailed) { client, serverURL, path, send in
                    try await client.downloadVersion(serverURL, path, version.id, destination)
                    await send(.versionOpened(ViewedVersion(version: version, url: destination)))
                }

            case let .versionOpened(viewed):
                guard state.openingVersionID == viewed.id else { return removeTemporaryCopy(viewed.url) }
                state.openingVersionID = nil
                state.viewedVersion = viewed
                return .none

            case .viewedVersionClosed:
                let url = state.viewedVersion?.url
                state.viewedVersion = nil
                return removeTemporaryCopy(url)

            case .viewedVersionRestoreTapped:
                guard let version = state.viewedVersion?.version else { return .none }
                let clock = clock
                return .concatenate(
                    .send(.viewedVersionClosed),
                    .run { send in
                        try await clock.sleep(for: BrowseFeature.Constants.previewActionSettleDelay)
                        await send(.restorePrompted(version))
                    }
                )

            case let .restorePrompted(version):
                return .send(.restoreButtonTapped(version))
        #endif

        default:
            return .none
        }
    }

    private func pickerFinished(_ state: inout State, _ delegate: DestinationPickerFeature.Action.Delegate) {
        state.replacePicker = nil
        let picking: FileVersion? = if case let .picking(version) = state.dialog {
            version
        } else {
            nil
        }
        state.dialog = nil
        if case let .confirmed(destination) = delegate, let picking {
            state.dialog = .replace(VersionReplacement(version: picking, targetPath: destination))
        }
    }

    func present(_ dialog: VersionsDialog, _ state: inout State) {
        state.replacePicker = nil
        state.dialog = dialog
    }

    func dismiss(_ kind: VersionsDialog.Kind, _ state: inout State) {
        guard state.dialog?.kind == kind else { return }
        state.dialog = nil
        if kind == .picking {
            state.replacePicker = nil
        }
    }

    func viewText(_ state: inout State, _ version: FileVersion) -> Effect<Action> {
        guard let serverURL = state.serverURL, let item = state.item else { return .none }
        state.notice = nil
        let filesClient = filesClient
        return .run { send in
            do {
                let text = try await filesClient.versionText(serverURL, item.id, version.id)
                let head = text.content.prefix(Self.textCharacterLimit)
                await send(.textLoaded(
                    VersionTextPreview(
                        id: version.id,
                        title: version.label ?? VersionFormat.date(text.modifiedAt),
                        content: String(head),
                        isTruncated: head.endIndex != text.content.endIndex
                    ),
                    fileID: item.id
                ))
            } catch {
                noteSessionExpiry(error)
                let message = (error as? FilesClientError)?.userMessage ?? error.localizedDescription
                await send(.textFailed(message, fileID: item.id))
            }
        }
    }

    #if os(iOS)
        func temporaryCopy(of version: FileVersion, target: FileItem?, in state: State) -> URL? {
            guard let name = state.downloadName(of: version, target: target) else { return nil }
            let folder = FileManager.default.temporaryDirectory
                .appendingPathComponent(uuid().uuidString, isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder.appendingPathComponent(name)
        }

        func removeTemporaryCopy(_ url: URL?) -> Effect<Action> {
            .run { _ in
                if let url {
                    try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
                }
            }
        }

        func download(_ state: inout State, _ version: FileVersion, of target: FileItem?) -> Effect<Action> {
            guard let destination = temporaryCopy(of: version, target: target, in: state) else { return .none }
            return perform(&state, on: target) { client, serverURL, path, send in
                try await client.downloadVersion(serverURL, path, version.id, destination)
                await send(.downloadReady(destination))
            }
        }
    #endif
}
