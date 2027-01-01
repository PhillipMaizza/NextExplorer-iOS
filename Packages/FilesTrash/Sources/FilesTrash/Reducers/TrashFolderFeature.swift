import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization

/// Inside a deleted folder: walk its subfolders, read a text file, and restore chosen entries (back
/// in their place inside the folder, or into a chosen folder) or the whole folder.
@Reducer
public struct TrashFolderFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var item: TrashItem
        /// Where inside the deleted folder the list is, "" for its top.
        var path = ""
        var phase: DataPhase = .idle
        var failureDetails = FailureDetails.hidden
        var entries: IdentifiedArrayOf<TrashEntry> = []
        var mode = Mode.browsing
        var selectedNames: Set<TrashEntry.ID> = []
        var restore: TrashRestoreFeature.State
        var text: TrashTextPreview.State = .closed
        var notice: TrashNotice?

        var now: Date {
            @Dependency(\.date.now) var now
            return now
        }

        var calendar: Calendar {
            @Dependency(\.calendar) var calendar
            return calendar
        }

        enum Mode: Equatable, Sendable {
            case browsing
            case selecting
            /// Restore Whole Folder is running: once it ends the folder is no longer in the trash.
            case restoringWholeFolder
        }

        var isSelecting: Bool {
            mode == .selecting
        }

        public init(serverURL: URL, item: TrashItem) {
            self.serverURL = serverURL
            self.item = item
            restore = TrashRestoreFeature.State(serverURL: serverURL)
        }

        /// The title: the folder's name at its top, else the subfolder shown.
        var title: String {
            path.split(separator: "/").last.map(String.init) ?? item.name
        }

        var canGoUp: Bool {
            !path.isEmpty
        }

        var crumbs: [PathCrumb] {
            let parts = path.split(separator: "/").map(String.init)
            return [PathCrumb(title: item.name, path: "")] + parts.indices.map {
                PathCrumb(title: parts[$0], path: parts[...$0].joined(separator: "/"))
            }
        }

        var openedEntry: TrashEntry? {
            guard let opened = text.opened else { return nil }
            return entries.first { $0.path(in: path) == opened.path }
        }

        var selectedEntries: [TrashEntry] {
            entries.filter { selectedNames.contains($0.id) }
        }

        var isAllSelected: Bool {
            !entries.isEmpty && selectedNames.count == entries.count
        }
    }

    public enum Action: Equatable, Sendable {
        case task
        case retryButtonTapped
        case failureDetailsButtonTapped
        case loadResponse(path: String, Result<TrashFolderListing, FilesClientError>)
        case entryButtonTapped(TrashEntry)
        case upButtonTapped
        case crumbButtonTapped(path: String)
        case selectModeToggled
        case selectionToggled(TrashEntry.ID)
        case selectAllButtonTapped
        case restoreButtonTapped([TrashEntry])
        case restoreToButtonTapped([TrashEntry])
        case restoreFolderButtonTapped
        case textDismissed
        case textResponse(Result<TrashText, FilesClientError>)
        case restore(TrashRestoreFeature.Action)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            /// Entries left the trash, or the whole folder did and this screen closes.
            case restored(isWholeFolder: Bool)
        }
    }

    enum CancelID {
        case load, text
    }

    @Dependency(\.filesClient) var filesClient

    init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.restore, action: \.restore) {
            TrashRestoreFeature()
        }
        Reduce { state, action in
            switch action {
            case .task:
                guard state.phase.shouldLoadOnAppear else { return .none }
                return load(&state)

            case .failureDetailsButtonTapped:
                state.failureDetails.toggle()
                return .none

            case .retryButtonTapped:
                return load(&state)

            case let .loadResponse(path, .success(listing)):
                guard path == state.path else { return .none }
                state.phase = .loaded
                state.item = listing.item
                state.entries = IdentifiedArrayOf.firstWins(listing.entries)
                if state.text.opened != nil, state.openedEntry == nil {
                    state.text = .closed
                    return .cancel(id: CancelID.text)
                }
                return .none

            case let .loadResponse(path, .failure(error)):
                guard path == state.path else { return .none }
                state.phase = .failure(error, message: error == .offline ? nil : L10n.Trash.folderLoadFailed)
                return .none

            case let .entryButtonTapped(entry):
                if state.isSelecting {
                    return .send(.selectionToggled(entry.id))
                }
                if entry.isDirectory {
                    state.path = entry.path(in: state.path)
                    return load(&state)
                }
                guard TrashTextPreview.canOpen(name: entry.name) else { return .none }
                return TrashTextPreview.open(
                    &state.text,
                    opened: .init(itemID: state.item.id, path: entry.path(in: state.path), name: entry.name),
                    serverURL: state.serverURL,
                    filesClient: filesClient
                )
                .map(Action.textResponse)
                .cancellable(id: CancelID.text, cancelInFlight: true)

            case .upButtonTapped:
                guard state.canGoUp else { return .none }
                state.path = state.path.split(separator: "/").dropLast().joined(separator: "/")
                return load(&state)

            case let .crumbButtonTapped(path):
                guard path != state.path else { return .none }
                state.path = path
                return load(&state)

            case let .textResponse(result):
                if let error = state.text.receive(result) {
                    state.notice = .after(state.notice, title: error.userMessage, kind: .failure)
                }
                return .none

            case .textDismissed:
                state.text = .closed
                return .cancel(id: CancelID.text)

            case .selectModeToggled:
                switch state.mode {
                case .restoringWholeFolder: return .none
                case .selecting: state.mode = .browsing
                case .browsing: state.mode = .selecting
                }
                state.selectedNames = []
                return .none

            case let .selectionToggled(name):
                state.selectedNames.formSymmetricDifference([name])
                return .none

            case .selectAllButtonTapped:
                state.selectedNames = state.isAllSelected ? [] : Set(state.entries.map(\.id))
                return .none

            case let .restoreButtonTapped(entries):
                guard let target = target(state, entries) else { return .none }
                return .send(.restore(.restore(target, shareCount: entries.reduce(0) { $0 + $1.shareCount })))

            case let .restoreToButtonTapped(entries):
                guard let target = target(state, entries) else { return .none }
                return .send(.restore(.restoreTo(
                    target,
                    items: entries.map { FileItem(trashed: $0.name, isDirectory: $0.isDirectory) },
                    shareCount: entries.reduce(0) { $0 + $1.shareCount }
                )))

            case .restoreFolderButtonTapped:
                guard !state.restore.isRestoring else { return .none }
                state.mode = .restoringWholeFolder
                return .send(.restore(.restore(.items([state.item.id]), shareCount: state.item.shareCount)))

            case .restore(.delegate(.finished)):
                let wasWholeFolder = state.mode == .restoringWholeFolder
                state.mode = .browsing
                state.selectedNames = []
                guard !wasWholeFolder else {
                    return .send(.delegate(.restored(isWholeFolder: true)))
                }
                return .merge(load(&state), .send(.delegate(.restored(isWholeFolder: false))))

            case .restore(.shareChoiceDismissed), .restore(.cancelButtonTapped), .restore(.response(.failure)):
                keepFolderOpen(&state)
                return .none

            case let .restore(.response(.success(result))) where result.succeeded.isEmpty:
                keepFolderOpen(&state)
                return .none

            case .restore, .delegate:
                return .none
            }
        }
    }

    private func keepFolderOpen(_ state: inout State) {
        guard state.mode == .restoringWholeFolder else { return }
        state.mode = .browsing
    }

    /// The chosen entries by their path inside the deleted folder. One request never names an entry
    /// inside another, which the server refuses; entries listed side by side never are.
    private func target(_ state: State, _ entries: [TrashEntry]) -> TrashTarget? {
        guard !entries.isEmpty else { return nil }
        return .entries(itemID: state.item.id, paths: entries.map { $0.path(in: state.path) })
    }

    private func load(_ state: inout State) -> Effect<Action> {
        state.phase = .loading
        state.entries = []
        state.selectedNames = []
        let serverURL = state.serverURL
        let itemID = state.item.id
        let path = state.path
        let filesClient = filesClient
        return .run { send in
            try await send(.loadResponse(path: path, apiResult {
                try await filesClient.fetchTrashEntries(serverURL, itemID, path)
            }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }
}
