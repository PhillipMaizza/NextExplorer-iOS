import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization
import ShareUploads

extension BrowseFeature {
    func reduceLaunchFolder(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .launchFolderToggled(item):
            .send(.delegate(.tab(.launchFolderToggleRequested(path: item.id))))

        case .launchFolderBadgeTapped:
            .send(.delegate(.tab(.launchFolderInfoRequested)))

        case let .renameResponse(.success(result)):
            follow(&state, moves: [(result.originalID, result.renamed.id)])

        case let .transfer(.delegate(.transferred(outcome, _))) where outcome.operation == .move:
            follow(
                &state,
                moves: outcome.result.items.filter { !$0.isSkipped }.map { ($0.from, $0.to) }
            )

        case let .undoResponse(.success(entry)):
            follow(&state, moves: Self.launchFolderMoves(of: entry).map { ($0.to, $0.from) })

        case let .redoResponse(.success(entry)):
            follow(&state, moves: Self.launchFolderMoves(of: entry))

        default:
            .none
        }
    }

    static func launchFolderMoves(of entry: FileUndoEntry) -> [(from: String, to: String)] {
        switch entry.kind {
        case let .renamed(item, previousName):
            [(item.changing(name: previousName).id, item.id)]
        case let .moved(moves):
            moves.map { ($0.item.changing(path: $0.originalParent).id, $0.item.id) }
        case .created, .madeNew, .trashed:
            []
        }
    }

    private func follow(_ state: inout State, moves: [(from: String, to: String)]) -> Effect<Action> {
        guard !moves.isEmpty else { return .none }
        let store = offlineFileStore.pinned(to: state.cacheScope)
        let uploadDefaults = uploadDefaults
        let accountID = state.cacheScope
        return .merge(
            followLaunchFolder(&state, moves: moves),
            .run { _ in
                var defaults = uploadDefaults.load(accountID)
                for move in moves {
                    store.followMove(move.from, move.to)
                    defaults.folderPath = defaults.folderPath?.followingMove(from: move.from, to: move.to)
                        ?? defaults.folderPath
                }
                if defaults != uploadDefaults.load(accountID) {
                    uploadDefaults.save(accountID, defaults)
                }
            }
        )
    }

    private func followLaunchFolder(_ state: inout State, moves: [(from: String, to: String)]) -> Effect<Action> {
        guard let launchFolder = state.launchFolder else { return .none }
        for move in moves {
            if let moved = launchFolder.followingMove(from: move.from, to: move.to) {
                return LaunchFolder.save(
                    moved,
                    to: state.$launchFolder,
                    accountID: state.cacheScope,
                    client: launchFolders
                )
            }
        }
        return .none
    }
}
