import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization

/// The person's trash: what they deleted (an administrator sees everyone's), restore in place or
/// into a folder, look inside a deleted folder or read a text file, and delete for good. Never
/// cached: the server forbids storing these answers, and nothing of it outlives the screen.
@Reducer
public struct TrashFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        public var phase: DataPhase = .idle
        var failureDetails = FailureDetails.hidden
        public var items: IdentifiedArrayOf<TrashItem> = []
        var isEnabled = true
        public var retentionDays: Int?
        var isSelecting = false
        var selectedIDs: Set<TrashItem.ID> = []
        /// Newest deletions first until the user picks another order; kept for the screen's life.
        var sortOption: TrashSortOption = .deletedOn
        var sortDirection: SortDirection = .descending
        /// A delete for good or Empty Trash waiting for its confirmation, then running.
        var confirmation: Confirmation?
        var confirmPhase: ConfirmPhase = .idle
        var restore: TrashRestoreFeature.State
        @Presents public var folder: TrashFolderFeature.State?
        var text: TrashTextPreview.State = .closed
        var notice: TrashNotice?
        var searchQuery = ""

        var now: Date {
            @Dependency(\.date.now) var now
            return now
        }

        var calendar: Calendar {
            @Dependency(\.calendar) var calendar
            return calendar
        }

        public init(serverURL: URL) {
            self.serverURL = serverURL
            restore = TrashRestoreFeature.State(serverURL: serverURL)
        }
    }

    enum Confirmation: Equatable, Sendable {
        case purge([TrashItem])
        /// An administrator dropping the record of an item whose volume is gone.
        case forget(TrashItem)
        case empty
    }

    public enum Action: Equatable, Sendable {
        case task
        case refreshPulled
        case refreshIfLoaded
        case folderUpRequested
        case retryButtonTapped
        case failureDetailsButtonTapped
        case loadResponse(Result<TrashListing, FilesClientError>)
        case itemButtonTapped(TrashItem)
        case selectModeToggled
        case selectionToggled(TrashItem.ID)
        case selectAllButtonTapped
        case selectionSwept(Set<TrashItem.ID>)
        case sortChanged(TrashSortOption, SortDirection)
        case searchQueryChanged(String)
        case restoreButtonTapped([TrashItem])
        case restoreToButtonTapped([TrashItem])
        case deletePermanentlyButtonTapped([TrashItem])
        case forgetButtonTapped(TrashItem)
        case emptyTrashButtonTapped
        case confirmationConfirmed
        case confirmationDismissed
        case purgeResponse(Result<TrashActionResult, FilesClientError>)
        case emptyResponse(Result<TrashEmptySummary, FilesClientError>)
        case openLocationButtonTapped(TrashItem)
        case textDismissed
        case textResponse(Result<TrashText, FilesClientError>)
        case restore(TrashRestoreFeature.Action)
        case folder(PresentationAction<TrashFolderFeature.Action>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case openPath(path: String, title: String)
            /// Items went back into folders: listings on screen read them again.
            case restored
        }
    }

    enum CancelID {
        case load, mutation, text
    }

    @Dependency(\.filesClient) var filesClient

    public init() {}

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

            case .refreshPulled, .retryButtonTapped:
                return load(&state)

            case .refreshIfLoaded:
                return state.phase.hasLoaded ? load(&state) : .none

            case .folderUpRequested:
                guard let folder = state.folder else { return .none }
                return .send(.folder(folder.canGoUp ? .presented(.upButtonTapped) : .dismiss))

            case .restore(.delegate(.finished)):
                state.isSelecting = false
                state.selectedIDs = []
                return .merge(load(&state), .send(.delegate(.restored)))

            case let .folder(.presented(.delegate(.restored(isWholeFolder)))):
                if isWholeFolder {
                    // The folder's screen closes, and its toast with it: the list shows the result and its Undo.
                    if let finished = state.folder?.restore, let notice = finished.notice {
                        state.restore.undoable = finished.undoable
                        state.restore.notice = TrashNotice.after(
                            state.restore.notice,
                            title: notice.title,
                            reason: notice.reason,
                            kind: notice.kind
                        )
                    }
                    state.folder = nil
                }
                return .merge(load(&state), .send(.delegate(.restored)))

            case let .loadResponse(.success(listing)):
                return received(listing, into: &state)

            case let .loadResponse(.failure(error)):
                // A reload over a list on screen keeps it and says why in a toast.
                if state.items.isEmpty {
                    state.phase = .failure(error, message: error == .offline ? nil : L10n.Trash.loadFailed)
                } else {
                    state.phase = .loaded
                    state.notice = TrashNotice.after(state.notice, title: error.userMessage, kind: .failure)
                }
                return .none

            case let .searchQueryChanged(query):
                state.searchQuery = query
                state.selectedIDs.formIntersection(state.displayedItems.map(\.id))
                return .none

            case let .itemButtonTapped(item):
                if state.isSelecting {
                    return .send(.selectionToggled(item.id))
                }
                guard item.isAvailable else { return .none }
                if item.isDirectory {
                    state.folder = TrashFolderFeature.State(serverURL: state.serverURL, item: item)
                    return .none
                }
                guard TrashTextPreview.canOpen(name: item.name) else { return .none }
                return TrashTextPreview.open(
                    &state.text,
                    opened: .init(itemID: item.id, path: "", name: item.name),
                    serverURL: state.serverURL,
                    filesClient: filesClient
                )
                .map(Action.textResponse)
                .cancellable(id: CancelID.text, cancelInFlight: true)

            case let .textResponse(result):
                if let error = state.text.receive(result) {
                    state.notice = .after(state.notice, title: error.userMessage, kind: .failure)
                }
                return .none

            case .textDismissed:
                state.text = .closed
                return .cancel(id: CancelID.text)

            case .selectModeToggled:
                state.isSelecting.toggle()
                state.selectedIDs = []
                return .none

            case let .selectionToggled(id):
                state.selectedIDs.formSymmetricDifference([id])
                return .none

            case .selectAllButtonTapped:
                state.selectedIDs = state.isAllSelected ? [] : Set(state.displayedItems.map(\.id))
                return .none

            case let .selectionSwept(ids):
                guard state.isSelecting else { return .none }
                state.selectedIDs = ids.intersection(state.items.ids)
                return .none

            case let .sortChanged(option, direction):
                state.sortOption = option
                state.sortDirection = direction
                return .none

            case let .restoreButtonTapped(items):
                let available = items.filter(\.isAvailable)
                guard !available.isEmpty else { return .none }
                return .send(.restore(.restore(.items(available.map(\.id)), shareCount: available.shareCount)))

            case let .restoreToButtonTapped(items):
                let available = items.filter(\.isAvailable)
                guard !available.isEmpty else { return .none }
                return .send(.restore(.restoreTo(.items(available.map(\.id)), shareCount: available.shareCount)))

            case let .deletePermanentlyButtonTapped(items):
                guard !items.isEmpty, state.confirmPhase == .idle else { return .none }
                state.confirmation = .purge(items)
                state.confirmPhase.ask()
                return .none

            case let .forgetButtonTapped(item):
                guard state.confirmPhase == .idle else { return .none }
                state.confirmation = .forget(item)
                state.confirmPhase.ask()
                return .none

            case .emptyTrashButtonTapped:
                guard !state.items.isEmpty, state.confirmPhase == .idle else { return .none }
                state.confirmation = .empty
                state.confirmPhase.ask()
                return .none

            case .confirmationDismissed:
                state.confirmPhase.cancel()
                if state.confirmPhase == .idle {
                    state.confirmation = nil
                }
                return .none

            case .confirmationConfirmed:
                guard state.confirmPhase.isConfirming, let confirmation = state.confirmation else { return .none }
                state.confirmPhase = .running
                let serverURL = state.serverURL
                let filesClient = filesClient
                switch confirmation {
                case let .purge(items):
                    return purge(items.map(\.id), forget: false, serverURL: serverURL)
                case let .forget(item):
                    return purge([item.id], forget: true, serverURL: serverURL)
                case .empty:
                    return .run { send in
                        try await send(.emptyResponse(apiResult { try await filesClient.emptyTrash(serverURL) }))
                    }
                    .cancellable(id: CancelID.mutation, cancelInFlight: true)
                }

            case let .purgeResponse(result):
                state.confirmPhase = .idle
                state.confirmation = nil
                state.isSelecting = false
                state.selectedIDs = []
                state.notice = Self.notice(after: result, previous: state.notice)
                return load(&state)

            case let .emptyResponse(result):
                state.confirmPhase = .idle
                state.confirmation = nil
                state.isSelecting = false
                state.selectedIDs = []
                state.notice = Self.notice(after: result, previous: state.notice)
                return load(&state)

            case let .openLocationButtonTapped(item):
                guard let path = item.openPath, let last = path.split(separator: "/").last else { return .none }
                let title = PersonalSpace.displayName(forSegment: String(last), isFirstSegment: !path.contains("/"))
                return .send(.delegate(.openPath(path: path, title: title)))

            case .restore, .folder, .delegate:
                return .none
            }
        }
        .ifLet(\.$folder, action: \.folder) {
            TrashFolderFeature()
        }
    }

    private func load(_ state: inout State) -> Effect<Action> {
        if !state.phase.hasLoaded || state.phase.errorMessage != nil {
            state.phase = .loading
        }
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.loadResponse(apiResult { try await filesClient.fetchTrash(serverURL) }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    static func notice(
        after result: Result<TrashActionResult, FilesClientError>,
        previous: TrashNotice?
    ) -> TrashNotice {
        switch result {
        case let .success(result):
            var lines: [String] = []
            if !result.succeeded.isEmpty {
                lines.append(L10n.Trash.deletedPermanently(result.succeeded.count))
            }
            if let failure = result.failed.first {
                lines.append(L10n.Trash.notDeleted(result.failed.count))
                lines.append(failure.status.reason)
            }
            return .after(
                previous,
                lines: lines,
                kind: result.succeeded.isEmpty ? .failure : (result.failed.isEmpty ? .success : .partial)
            )
        case let .failure(error):
            return .after(previous, title: error.userMessage, kind: .failure)
        }
    }

    static func notice(
        after result: Result<TrashEmptySummary, FilesClientError>,
        previous: TrashNotice?
    ) -> TrashNotice {
        switch result {
        case let .success(summary):
            var lines = [L10n.Trash.emptied(summary.purged)]
            if summary.leftBehind > 0 {
                lines.append(L10n.Trash.leftBehind(summary.leftBehind))
            }
            return .after(
                previous,
                lines: lines,
                kind: summary.leftBehind == 0 ? .success : (summary.purged == 0 ? .failure : .partial)
            )
        case let .failure(error):
            return .after(previous, title: error.userMessage, kind: .failure)
        }
    }
}

extension [TrashItem] {
    var shareCount: Int {
        reduce(0) { $0 + $1.shareCount }
    }
}

private extension TrashFeature {
    func received(_ listing: TrashListing, into state: inout State) -> Effect<Action> {
        state.phase = .loaded
        state.items = IdentifiedArrayOf.firstWins(listing.items)
        state.isEnabled = listing.isEnabled
        state.retentionDays = listing.retentionDays
        state.selectedIDs.formIntersection(state.items.ids)
        if let opened = state.text.opened, state.items[id: opened.itemID] == nil {
            state.text = .closed
            return .cancel(id: CancelID.text)
        }
        return .none
    }

    func purge(_ ids: [TrashItem.ID], forget: Bool, serverURL: URL) -> Effect<Action> {
        .run { [filesClient] send in
            try await send(.purgeResponse(apiResult { try await filesClient.purgeTrash(serverURL, ids, forget) }))
        }
        .cancellable(id: CancelID.mutation, cancelInFlight: true)
    }
}
