import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization

/// Restoring from the trash, shared by the trash list and a deleted folder: asks what to do with
/// the share links when there are any, picks a folder for Restore To, runs the request, and words
/// the result. The owner reloads when it hears `delegate(.finished)`.
@Reducer
public struct TrashRestoreFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var awaiting: Awaiting?
        @Presents var destinationPicker: DestinationPickerFeature.State?
        var phase: Phase = .idle
        var notice: TrashNotice?
        /// What the last restore brought back, for the toast's Undo to move to the trash again.
        var undoable: [FileItem] = []
        var stayedCount = 0

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        var isRestoring: Bool {
            phase != .idle
        }
    }

    /// A restore in place is quick; one into a chosen folder copies, reports how far it is (`nil`
    /// until the server says) and can be stopped.
    enum Phase: Equatable, Sendable {
        case idle
        case inPlace
        case toFolder(progress: Double?)
    }

    @CasePathable
    @dynamicMemberLookup
    enum Awaiting: Equatable, Sendable {
        case shareChoice(Request)
        case destination(Request)
    }

    struct Request: Equatable, Sendable {
        let target: TrashTarget
        var destination: String?
        let shareCount: Int
        var stayedCount = 0
    }

    public enum Action: Equatable, Sendable {
        case restore(TrashTarget, shareCount: Int, stayedCount: Int = 0)
        case restoreTo(TrashTarget, items: [FileItem], shareCount: Int, stayedCount: Int = 0)
        case destinationPicker(PresentationAction<DestinationPickerFeature.Action>)
        case shareChoiceMade(ShareLinkChoice)
        case shareChoiceDismissed
        case cancelButtonTapped
        case progressed(Double)
        case undoButtonTapped
        case undoResponse(Result<DeleteOutcome, FilesClientError>)
        case response(Result<TrashActionResult, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            /// Something may have left the trash: reload.
            case finished
        }
    }

    enum CancelID {
        case restore, undo
    }

    @Dependency(\.filesClient) var filesClient

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .restore(target, shareCount, stayedCount):
                return ask(&state, Request(target: target, shareCount: shareCount, stayedCount: stayedCount))

            case let .restoreTo(target, items, shareCount, stayedCount):
                guard !state.isRestoring else { return .none }
                state.awaiting = .destination(Request(
                    target: target,
                    shareCount: shareCount,
                    stayedCount: stayedCount
                ))
                state.destinationPicker = DestinationPickerFeature.State(
                    serverURL: state.serverURL,
                    restoringFrom: "",
                    items: items
                )
                return .none

            case let .destinationPicker(.presented(.delegate(.confirmed(destination)))):
                state.destinationPicker = nil
                guard var request = state.awaiting?.destination else { return .none }
                state.awaiting = nil
                request.destination = destination
                return ask(&state, request)

            case .destinationPicker(.presented(.delegate(.cancelled))):
                state.destinationPicker = nil
                state.awaiting = nil
                return .none

            case .destinationPicker(.dismiss) where state.awaiting?.destination != nil:
                state.awaiting = nil
                return .none

            case .destinationPicker:
                return .none

            case let .shareChoiceMade(choice):
                guard let request = state.awaiting?.shareChoice else { return .none }
                state.awaiting = nil
                return run(&state, request, shares: choice)

            case .shareChoiceDismissed:
                guard state.awaiting?.shareChoice != nil else { return .none }
                state.awaiting = nil
                return .none

            case .cancelButtonTapped:
                // Closing the request stops the server; what had not started stays in the trash.
                guard state.isRestoring else { return .none }
                state.phase = .idle
                return .merge(.cancel(id: CancelID.restore), .send(.delegate(.finished)))

            case let .progressed(fraction):
                guard case .toFolder = state.phase else { return .none }
                state.phase = .toFolder(progress: fraction)
                return .none

            case let .response(.success(result)):
                state.phase = .idle
                state.undoable = Self.restoredItems(in: result)
                state.notice = TrashNotice.after(
                    state.notice,
                    lines: Self.summary(of: result, stayedCount: state.stayedCount),
                    kind: Self.kind(of: result, canUndo: !state.undoable.isEmpty)
                )
                return .send(.delegate(.finished))

            case .undoButtonTapped:
                guard !state.isRestoring, !state.undoable.isEmpty else { return .none }
                let items = state.undoable
                state.undoable = []
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .run { send in
                    try await send(.undoResponse(apiResult {
                        try await filesClient.deleteItems(serverURL, items, false, nil)
                    }))
                }
                .cancellable(id: CancelID.undo, cancelInFlight: true)

            case let .undoResponse(.success(outcome)):
                let moved = outcome.trashedCount
                state.notice = TrashNotice.after(
                    state.notice,
                    title: moved > 0 ? L10n.Trash.movedToTrash(moved) : L10n.Trash.failureUnknown,
                    kind: moved == 0 ? .failure : .success
                )
                return .send(.delegate(.finished))

            case let .undoResponse(.failure(error)):
                state.notice = TrashNotice.after(
                    state.notice,
                    title: L10n.Error.undoFailed,
                    reason: error.userMessage,
                    kind: .failure
                )
                return .send(.delegate(.finished))

            case let .response(.failure(error)):
                state.phase = .idle
                state.undoable = []
                state.notice = TrashNotice.after(
                    state.notice,
                    title: L10n.Error.restoreFailed,
                    reason: error.userMessage,
                    kind: .failure
                )
                return .send(.delegate(.finished))

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$destinationPicker, action: \.destinationPicker) {
            DestinationPickerFeature()
        }
    }

    private func ask(_ state: inout State, _ request: Request) -> Effect<Action> {
        guard !state.isRestoring else { return .none }
        guard request.shareCount == 0 else {
            state.awaiting = .shareChoice(request)
            return .none
        }
        // Nothing to bring back; the choice is sent anyway, since the server needs one.
        return run(&state, request, shares: .drop)
    }

    private func run(_ state: inout State, _ request: Request, shares: ShareLinkChoice) -> Effect<Action> {
        state.stayedCount = request.stayedCount
        state.phase = request.destination == nil ? .inPlace : .toFolder(progress: nil)
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            let result = try await apiResult {
                try await withProgressActions(send: send, action: Action.progressed) { onProgress in
                    try await filesClient.restoreTrash(
                        serverURL,
                        request.target,
                        request.destination,
                        shares,
                        onProgress
                    )
                }
            }
            await send(.response(result))
        }
        .cancellable(id: CancelID.restore, cancelInFlight: true)
    }

    /// The restored items as Browse addresses them (parent folder and name), for Undo. An item the
    /// server gave no folder for (one this user cannot open) cannot be sent back.
    static func restoredItems(in result: TrashActionResult) -> [FileItem] {
        result.succeeded.compactMap { entry in
            guard let parent = entry.path, let name = entry.restoredName ?? entry.name else { return nil }
            return FileItem(name: name, path: parent, dateModified: .distantPast, size: 0, kind: "")
        }
    }

    private static let maxRenamedLines = 3

    static func kind(of result: TrashActionResult, canUndo: Bool) -> TrashNotice.Kind {
        guard !result.succeeded.isEmpty else { return .failure }
        guard result.failed.isEmpty else { return canUndo ? .undoablePartial : .partial }
        return canUndo ? .undoable : .success
    }

    /// Counts, renamed items, share links and failures, one line each: the first is the title.
    static func summary(of result: TrashActionResult, stayedCount: Int = 0) -> [String] {
        var lines: [String] = []
        if !result.succeeded.isEmpty {
            lines.append(L10n.Trash.restored(result.succeeded.count))
        }
        let renamed = result.succeeded.filter(\.isRenamed)
        lines += renamed.prefix(maxRenamedLines).map { L10n.Trash.renamed($0.name ?? "", $0.restoredName ?? "") }
        if renamed.count > maxRenamedLines {
            lines.append(L10n.FileInfo.moreSelected(renamed.count - maxRenamedLines))
        }
        if result.sharesRestored > 0 {
            lines.append(L10n.Trash.sharesRestored(result.sharesRestored))
        }
        if result.sharesDropped > 0 {
            lines.append(L10n.Trash.sharesDropped(result.sharesDropped))
        }
        if let failure = result.failed.first {
            lines.append(
                result.failed.count == 1 && failure.name != nil
                    ? L10n.Trash.notRestoredNamed(failure.name ?? "")
                    : L10n.Trash.notRestored(result.failed.count)
            )
            lines.append(failure.status.reason)
        }
        if stayedCount > 0 {
            lines.append(L10n.Trash.stayedUnavailable(stayedCount))
        }
        return lines
    }
}

/// A result to show once as a toast: `sequence` makes a repeat of the same title show again.
struct TrashNotice: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case success, undoable, partial, undoablePartial, failure
    }

    let title: String
    let reason: String?
    let kind: Kind
    let sequence: Int

    static func after(_ previous: TrashNotice?, title: String, reason: String? = nil, kind: Kind) -> TrashNotice {
        TrashNotice(title: title, reason: reason, kind: kind, sequence: (previous?.sequence ?? 0) + 1)
    }

    static func after(_ previous: TrashNotice?, lines: [String], kind: Kind) -> TrashNotice {
        let reason = lines.dropFirst().joined(separator: "\n")
        return after(previous, title: lines.first ?? "", reason: reason.isEmpty ? nil : reason, kind: kind)
    }
}

public extension TrashActionResult.Status {
    /// Why an item could not be restored, as one sentence.
    var reason: String {
        switch self {
        case .forbidden: L10n.Trash.failureForbidden
        case .destinationForbidden: L10n.Trash.failureDestinationForbidden
        case .blocked: L10n.Trash.failureBlocked
        case .invalidDestination: L10n.Trash.failureInvalidDestination
        case .unavailable: L10n.Trash.failureUnavailable
        case .busy: L10n.Trash.failureBusy
        case .lost: L10n.Trash.failureLost
        case .notFound: L10n.Trash.failureNotFound
        case .cancelled: L10n.Trash.failureCancelled
        case .restored, .purged, .forgotten, .unknown: L10n.Trash.failureUnknown
        }
    }

    internal var deleteReason: String {
        switch self {
        case .forbidden: L10n.Trash.deleteForbidden
        case .destinationForbidden, .blocked, .invalidDestination, .unavailable, .busy, .lost, .notFound,
             .cancelled, .restored, .purged, .forgotten, .unknown: reason
        }
    }
}
