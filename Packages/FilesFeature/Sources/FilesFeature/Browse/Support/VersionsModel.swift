#if os(macOS)
    import AppKit
#endif
import ComposableArchitecture
import CoreModels
import Dependencies
import FilesClient
import FolderPickerFeature
import Localization
import Observation
import SwiftUI

/// One file's version history in Get Info, and what the Versions section can do with it:
/// restore, download, save as a copy, rename, keep, delete. Each change reloads the history.
@MainActor
@Observable
final class VersionsModel {
    private(set) var histories: [FileItem.ID: FileVersionHistory] = [:]
    private(set) var isServerEnabled = false
    var errorMessage: String?
    /// What the last change did, shown under the versions until the next one.
    var statusMessage: String?
    var revealRequest: FileItem.ID?
    var dialog: VersionsDialog?
    #if os(iOS)
        var sharedDownload: KeptFilesShare?
    #endif

    @ObservationIgnored @Dependency(\.filesClient) private var filesClient
    @ObservationIgnored private var serverURL: URL?
    @ObservationIgnored private var account: String?
    @ObservationIgnored private var featuresServerURL: URL?
    private var item: FileItem?
    /// After a change that touches the file or its folder, so the listing refreshes.
    @ObservationIgnored var onFilesChanged: () -> Void = {}
    @ObservationIgnored var onMenuFailure: (String) -> Void = { _ in }
    @ObservationIgnored var onMenuSuccess: (String) -> Void = { _ in }

    var versionToRestore: FileVersion? {
        get {
            if case let .restore(version, _) = dialog {
                version
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .restore($0, target: nil) }, where: { $0.isRestore }) }
    }

    var restoreTarget: FileItem? {
        if case let .restore(_, target) = dialog {
            target
        } else {
            nil
        }
    }

    var versionToDelete: FileVersion? {
        get {
            if case let .delete(version) = dialog {
                version
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .delete($0) }, where: { $0.isDelete }) }
    }

    var versionToRename: FileVersion? {
        get {
            if case let .rename(version, _) = dialog {
                version
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .rename($0, draft: $0.label ?? "") }, where: { $0.isRename }) }
    }

    var renameDraft: String {
        get {
            if case let .rename(_, draft) = dialog {
                draft
            } else {
                ""
            }
        }
        set {
            if case let .rename(version, _) = dialog {
                dialog = .rename(version, draft: newValue)
            }
        }
    }

    var textPreview: VersionTextPreview? {
        get {
            if case let .text(preview) = dialog {
                preview
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .text($0) }, where: { $0.isText }) }
    }

    var replacePicker: StoreOf<DestinationPickerFeature>? {
        get {
            if case let .picking(store) = dialog {
                store
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .picking($0) }, where: { $0.isPicking }) }
    }

    var replacement: VersionReplacement? {
        get {
            if case let .replace(replacement) = dialog {
                replacement
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .replace($0) }, where: { $0.isReplace }) }
    }

    var isConfirmingDeleteAll: Bool {
        get { dialog == .deleteAll }
        set { dialog = replacing(newValue ? true : nil, in: { _ in .deleteAll }, where: { $0 == .deleteAll }) }
    }

    private func replacing<Value>(
        _ value: Value?,
        in make: (Value) -> VersionsDialog,
        where isCurrent: (VersionsDialog) -> Bool
    ) -> VersionsDialog? {
        if let value {
            return make(value)
        }
        guard let dialog, isCurrent(dialog) else { return dialog }
        return nil
    }

    var history: FileVersionHistory? {
        item.flatMap { histories[$0.id] }
    }

    func history(for item: FileItem) -> FileVersionHistory? {
        histories[item.id]
    }

    func load(item: FileItem, serverURL: URL, account: String, settle: Duration = .zero) async {
        if self.serverURL != serverURL || self.account != account {
            histories = [:]
            featuresServerURL = nil
        }
        self.item = item
        self.serverURL = serverURL
        self.account = account
        errorMessage = nil
        statusMessage = nil
        guard !item.isDirectory else { return }
        if settle > .zero {
            try? await Task.sleep(for: settle)
            guard !Task.isCancelled else { return }
        }
        if featuresServerURL != serverURL, let features = try? await filesClient.serverFeatures(serverURL) {
            featuresServerURL = serverURL
            isServerEnabled = features.isVersionsEnabled
        }
        guard !Task.isCancelled, let loaded = try? await filesClient.fetchVersions(serverURL, item.id),
              self.serverURL == serverURL, self.account == account else { return }
        isServerEnabled = loaded.isEnabled
        histories[item.id] = loaded
    }

    func menuPhase(for item: FileItem) -> VersionsMenuPhase {
        guard !item.isDirectory, isServerEnabled else { return .hidden }
        guard let history = histories[item.id] else { return item.id == self.item?.id ? .loading : .unloaded }
        return history.rights.canSee ? .loaded(history) : .hidden
    }

    func beginRestore(_ version: FileVersion, of item: FileItem) {
        dialog = .restore(version, target: item)
    }

    private static let textCharacterLimit = 200_000

    /// Whether versions of this file can be read as text: the editor's own list of text files.
    var canViewText: Bool {
        item.map { EditableTextFiles.isEditable(name: $0.name) } ?? false
    }

    /// Reads a version as text and opens it in a sheet. Nothing on the server changes.
    @discardableResult
    func viewText(_ version: FileVersion) -> Task<Void, Never>? {
        guard let serverURL, let item else { return nil }
        let client = filesClient
        statusMessage = nil
        return Task {
            do {
                let text = try await client.versionText(serverURL, item.id, version.id)
                guard self.item?.id == item.id else { return }
                errorMessage = nil
                let title = version.label ?? Self.date(text.modifiedAt)
                // One huge `Text` would stall the main thread, so only the start is shown.
                let head = text.content.prefix(Self.textCharacterLimit)
                textPreview = VersionTextPreview(
                    id: version.id,
                    title: title,
                    content: String(head),
                    isTruncated: head.endIndex != text.content.endIndex
                )
            } catch {
                noteSessionExpiry(error)
                guard self.item?.id == item.id else { return }
                errorMessage = (error as? FilesClientError)?.userMessage ?? error.localizedDescription
            }
        }
    }

    /// Opens the file chooser, starting in the file's own folder, to pick what the version replaces.
    func beginReplace(_ version: FileVersion) {
        guard let serverURL, let item else { return }
        replacePicker = Store(initialState: DestinationPickerFeature.State(serverURL: serverURL, replacing: item)) {
            VersionReplacePicker { [weak self] delegate in
                self?.pickerFinished(delegate, version: version)
            }
        }
    }

    func pickerFinished(_ delegate: DestinationPickerFeature.Action.Delegate, version: FileVersion) {
        replacePicker = nil
        if case let .confirmed(destination) = delegate {
            replacement = VersionReplacement(version: version, targetPath: destination)
        }
    }

    @discardableResult
    func replaceConfirmed(_ replacement: VersionReplacement) -> Task<Void, Never>? {
        self.replacement = nil
        let name = (replacement.targetPath as NSString).lastPathComponent
        return perform(
            changesFiles: true,
            success: L10n.FileInfo.versionReplaced(name)
        ) { client, serverURL, path in
            try await client.replaceWithVersion(serverURL, path, replacement.version.id, replacement.targetPath)
        }
    }

    /// The confirmations hand their version in: an alert may clear its binding before the
    /// button's action runs.
    @discardableResult
    func restoreConfirmed(_ version: FileVersion) -> Task<Void, Never>? {
        let target = restoreTarget
        versionToRestore = nil
        let name = (target ?? item)?.name ?? ""
        return perform(
            on: target,
            changesFiles: true,
            success: L10n.FileInfo.versionRestored(name)
        ) { client, serverURL, path in
            try await client.restoreVersion(serverURL, path, version.id)
        }
    }

    @discardableResult
    func saveCopy(_ version: FileVersion, of target: FileItem? = nil) -> Task<Void, Never>? {
        guard let folder = (target ?? item)?.path else { return nil }
        return perform(on: target, changesFiles: true) { client, serverURL, path in
            _ = try await client.copyVersion(serverURL, path, version.id, folder)
        }
    }

    func beginRename(_ version: FileVersion) {
        dialog = .rename(version, draft: version.label ?? "")
    }

    func renameConfirmed(_ version: FileVersion) {
        let label = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        versionToRename = nil
        perform { client, serverURL, path in
            _ = try await client.updateVersion(serverURL, path, version.id, label, nil)
        }
    }

    @discardableResult
    func togglePin(_ version: FileVersion) -> Task<Void, Never>? {
        perform { client, serverURL, path in
            _ = try await client.updateVersion(serverURL, path, version.id, nil, !version.isPinned)
        }
    }

    func deleteConfirmed(_ version: FileVersion) {
        versionToDelete = nil
        perform { client, serverURL, path in
            try await client.deleteVersions(serverURL, path, [version.id], false)
        }
    }

    func deleteAllConfirmed() {
        isConfirmingDeleteAll = false
        perform { client, serverURL, path in
            try await client.deleteVersions(serverURL, path, [], true)
        }
    }

    // Asks where to save, named like the server names a copy, then downloads the version there.
    #if os(macOS)
        func download(_ version: FileVersion, of target: FileItem? = nil) {
            guard let file = target ?? item else { return }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = Self.copyName(for: file.name, version: version)
            guard panel.runModal() == .OK, let destination = panel.url else { return }
            perform(on: target) { client, serverURL, path in
                try await client.downloadVersion(serverURL, path, version.id, destination)
            }
        }
    #else
        @discardableResult
        func download(_ version: FileVersion, of target: FileItem? = nil) -> Task<Void, Never>? {
            guard let file = target ?? item else { return nil }
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
                .appendingPathComponent(Self.copyName(for: file.name, version: version))
            return perform(on: target) { [weak self] client, serverURL, path in
                try FileManager.default.createDirectory(
                    at: destination.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try await client.downloadVersion(serverURL, path, version.id, destination)
                await self?.share(destination)
            }
        }

        func shareFinished() {
            if let url = sharedDownload?.urls.first {
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
            sharedDownload = nil
        }

        private func share(_ url: URL) {
            sharedDownload = KeptFilesShare(urls: [url])
        }
    #endif

    /// Runs one change, then reloads the history. The task is handed back for tests to await.
    @discardableResult
    private func perform(
        on target: FileItem? = nil,
        changesFiles: Bool = false,
        success: String? = nil,
        _ operation: @escaping @Sendable (FilesClient, URL, String) async throws -> Void
    ) -> Task<Void, Never>? {
        guard let serverURL, let file = target ?? item else { return nil }
        let account = account
        let isFromMenu = target != nil
        let client = filesClient
        let onFilesChanged = onFilesChanged
        statusMessage = nil
        return Task {
            do {
                try await operation(client, serverURL, file.id)
                if changesFiles {
                    onFilesChanged()
                }
                if isFromMenu, let success {
                    onMenuSuccess(success)
                }
                let refreshed = try? await client.fetchVersions(serverURL, file.id)
                guard self.serverURL == serverURL, self.account == account else { return }
                if let refreshed {
                    histories[file.id] = refreshed
                }
                guard self.item?.id == file.id else { return }
                errorMessage = nil
                statusMessage = success
            } catch {
                noteSessionExpiry(error)
                let message = (error as? FilesClientError)?.userMessage ?? error.localizedDescription
                if isFromMenu {
                    onMenuFailure(message)
                } else if self.item?.id == file.id {
                    errorMessage = message
                }
            }
        }
    }

    static func date(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    /// The file name with the capture date and time appended, like the server's own name for a copy.
    private static func copyName(for rawName: String, version: FileVersion) -> String {
        let fileName = SafeFileName.component(rawName)
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        let stamp = version.modifiedAt.formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let name = "\(base) (\(stamp))"
        return ext.isEmpty ? name : "\(name).\(ext)"
    }
}

enum VersionsMenuPhase: Equatable {
    case hidden
    case unloaded
    case loading
    case loaded(FileVersionHistory)
}

enum VersionsDialog: Equatable {
    case restore(FileVersion, target: FileItem?)
    case rename(FileVersion, draft: String)
    case delete(FileVersion)
    case text(VersionTextPreview)
    case picking(StoreOf<DestinationPickerFeature>)
    case replace(VersionReplacement)
    case deleteAll

    var isRestore: Bool {
        if case .restore = self {
            true
        } else {
            false
        }
    }

    var isRename: Bool {
        if case .rename = self {
            true
        } else {
            false
        }
    }

    var isDelete: Bool {
        if case .delete = self {
            true
        } else {
            false
        }
    }

    var isText: Bool {
        if case .text = self {
            true
        } else {
            false
        }
    }

    var isPicking: Bool {
        if case .picking = self {
            true
        } else {
            false
        }
    }

    var isReplace: Bool {
        if case .replace = self {
            true
        } else {
            false
        }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case let (.restore(a, at), .restore(b, bt)): a == b && at == bt
        case let (.rename(a, ad), .rename(b, bd)): a == b && ad == bd
        case let (.delete(a), .delete(b)): a == b
        case let (.text(a), .text(b)): a == b
        case let (.picking(a), .picking(b)): a === b
        case let (.replace(a), .replace(b)): a == b
        case (.deleteAll, .deleteAll): true
        default: false
        }
    }
}

/// A version going into another file, ready to confirm.
struct VersionReplacement: Equatable {
    let version: FileVersion
    let targetPath: String
}

/// The file chooser's own reducer plus a hook that hands its answer to the versions model.
private struct VersionReplacePicker: Reducer {
    typealias State = DestinationPickerFeature.State
    typealias Action = DestinationPickerFeature.Action

    let onFinish: @MainActor @Sendable (DestinationPickerFeature.Action.Delegate) -> Void

    var body: some ReducerOf<Self> {
        DestinationPickerFeature()
        Reduce { _, action in
            guard case let .delegate(delegate) = action else { return .none }
            return .run { _ in await onFinish(delegate) }
        }
    }
}

/// One version's text, ready for the sheet.
struct VersionTextPreview: Identifiable, Equatable {
    let id: String
    let title: String
    let content: String
    let isTruncated: Bool
}
