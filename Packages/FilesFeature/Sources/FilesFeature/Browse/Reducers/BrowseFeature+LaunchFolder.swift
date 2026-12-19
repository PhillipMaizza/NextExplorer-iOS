import ComposableArchitecture
import CoreModels
import FilesSupport
import Foundation
import Localization

extension BrowseFeature {
    func reduceLaunchFolder(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .launchFolderToggled(item):
            if let current = state.launchFolder, current != item.id {
                state.launchFolderPrompt = .change(LaunchFolderChange(old: current, new: item.id))
                return .none
            }
            return setLaunchFolder(&state, to: state.launchFolder == item.id ? nil : item.id)

        case .launchFolderChangeConfirmed:
            guard case let .change(change) = state.launchFolderPrompt else { return .none }
            state.launchFolderPrompt = nil
            return setLaunchFolder(&state, to: change.new)

        case .launchFolderChangeCancelled, .launchFolderInfoDismissed:
            state.launchFolderPrompt = nil
            return .none

        case .launchFolderBadgeTapped:
            state.launchFolderPrompt = .info
            return .none

        case let .renameResponse(.success(result)) where result.renamed.isDirectory:
            return followLaunchFolder(&state, moves: [(result.originalID, result.renamed.id)])

        case let .transfer(.delegate(.transferred(outcome, _))) where outcome.operation == .move:
            return followLaunchFolder(
                &state,
                moves: outcome.result.items.filter { !$0.isSkipped }.map { ($0.from, $0.to) }
            )

        case let .undoResponse(.success(entry)):
            return followLaunchFolder(&state, moves: Self.launchFolderMoves(of: entry).map { ($0.to, $0.from) })

        case let .redoResponse(.success(entry)):
            return followLaunchFolder(&state, moves: Self.launchFolderMoves(of: entry))

        default:
            return .none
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

    private func setLaunchFolder(_ state: inout State, to path: String?) -> Effect<Action> {
        state.launchFolderNotice = path.map { L10n.Browse.launchFolderSet(LaunchFolder.name(of: $0)) }
        return LaunchFolder.save(path, to: state.$launchFolder, accountID: state.cacheScope, client: launchFolders)
    }

    private func followLaunchFolder(_ state: inout State, moves: [(from: String, to: String)]) -> Effect<Action> {
        guard let launchFolder = state.launchFolder else { return .none }
        for move in moves {
            if let moved = LaunchFolder.following(launchFolder, from: move.from, to: move.to) {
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
