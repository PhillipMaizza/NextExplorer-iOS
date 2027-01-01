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
        var details: TrashItem?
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

        var openedItem: TrashItem? {
            details ?? text.opened.flatMap { items[id: $0.itemID] }
        }

        func opensDetails(_ item: TrashItem) -> Bool {
            !isSelecting && !(item.isAvailable && (item.isDirectory || TrashTextPreview.canOpen(name: item.name)))
        }

        public init(serverURL: URL) {
            self.serverURL = serverURL
            restore = TrashRestoreFeature.State(serverURL: serverURL)
        }
    }

    public enum TrashItemAction: Equatable, Sendable {
        case restore
        case restoreTo
        case deletePermanently
    }

    enum Confirmation: Equatable, Sendable {
        case purge([TrashItem])
        /// An administrator dropping the record of an item whose volume is gone.
        case forget(TrashItem)
        case empty([TrashItem])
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
        case emptyResponse(Result<TrashActionResult, FilesClientError>)
        case openLocationButtonTapped(TrashItem)
        case textDismissed
        case detailsButtonTapped(TrashItem)
        case detailsDismissed
        case openedItemActionTapped(TrashItemAction)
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

    static let sheetCloseDelay: Duration = .seconds(0.4)

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock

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
                    state.notice = Self.refreshFailed(error, after: state.notice)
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

            case let .detailsButtonTapped(item):
                state.details = item
                return .none

            case .detailsDismissed:
                state.details = nil
                return .none

            case let .openedItemActionTapped(action):
                guard let item = state.openedItem else { return .none }
                state.details = nil
                state.text = .closed
                let clock = clock
                return .run { send in
                    try await clock.sleep(for: Self.sheetCloseDelay)
                    switch action {
                    case .restore: await send(.restoreButtonTapped([item]))
                    case .restoreTo: await send(.restoreToButtonTapped([item]))
                    case .deletePermanently: await send(.deletePermanentlyButtonTapped([item]))
                    }
                }

            case let .textResponse(result):
                let opened = state.text.opened
                if let error = state.text.receive(result) {
                    state.notice = .after(
                        state.notice,
                        title: opened.map { L10n.Trash.openFailedNamed($0.name) } ?? error.userMessage,
                        reason: opened == nil ? nil : error.userMessage,
                        kind: .failure
                    )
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
                return .send(.restore(.restore(
                    .items(available.map(\.id)),
                    shareCount: available.shareCount,
                    stayedCount: items.count - available.count
                )))

            case let .restoreToButtonTapped(items):
                let available = items.filter(\.isAvailable)
                guard !available.isEmpty else { return .none }
                return .send(.restore(.restoreTo(
                    .items(available.map(\.id)),
                    shareCount: available.shareCount,
                    stayedCount: items.count - available.count
                )))

            case let .deletePermanentlyButtonTapped(items):
                guard !items.isEmpty, state.confirmPhase == .idle else { return .none }
                if items.count == 1, let item = items.first, !item.isAvailable {
                    state.confirmation = .forget(item)
                } else {
                    state.confirmation = .purge(items)
                }
                state.confirmPhase.ask()
                return .none

            case let .forgetButtonTapped(item):
                guard state.confirmPhase == .idle else { return .none }
                state.confirmation = .forget(item)
                state.confirmPhase.ask()
                return .none

            case .emptyTrashButtonTapped:
                guard !state.items.isEmpty, state.confirmPhase == .idle else { return .none }
                state.confirmation = .empty(Array(state.items))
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
                case let .empty(items):
                    let ids = items.map(\.id)
                    return .run { send in
                        try await send(.emptyResponse(apiResult {
                            try await filesClient.purgeTrash(serverURL, ids, false)
                        }))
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
                state.notice = Self.emptiedNotice(after: result, previous: state.notice)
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
}
