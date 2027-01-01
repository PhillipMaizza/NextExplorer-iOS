import ComposableArchitecture
import FilesSupport
import Foundation
import Localization
import ShareUploads

struct LaunchFolderChange: Equatable {
    let old: String
    let new: String
}

@Reducer
public struct LaunchFolderFeature {
    @ObservableState
    public struct State: Equatable {
        enum Notice: Equatable {
            case set(String)
            case missing(String)
        }

        enum Prompt: Equatable {
            case change(LaunchFolderChange)
            case info
        }

        let accountID: String
        var prompt: Prompt?
        var notice: Notice?
        @Shared(.inMemory(LaunchFolder.sharedKey)) var launchFolder: String?

        init() {
            @Dependency(\.cacheScope) var cacheScope
            accountID = cacheScope.current()
        }

        var change: LaunchFolderChange? {
            if case let .change(change) = prompt { change } else { nil }
        }

        var successMessage: String? {
            guard case let .set(path) = notice else { return nil }
            return L10n.Browse.launchFolderSet(LaunchFolder.name(of: path))
        }

        var errorMessage: String? {
            guard case let .missing(path) = notice else { return nil }
            return L10n.Browse.launchFolderMissing(LaunchFolder.name(of: path))
        }
    }

    public enum Action: Equatable, Sendable {
        case toggleRequested(path: String)
        case changeConfirmed
        case changeCancelled
        case infoRequested
        case infoDismissed
        case missingReported
    }

    @Dependency(\.launchFolders) var launchFolders

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .toggleRequested(path):
                if let current = state.launchFolder, current != path {
                    state.prompt = .change(LaunchFolderChange(old: current, new: path))
                    return .none
                }
                return save(&state, to: state.launchFolder == path ? nil : path)

            case .changeConfirmed:
                guard let change = state.change else { return .none }
                state.prompt = nil
                return save(&state, to: change.new)

            case .changeCancelled, .infoDismissed:
                state.prompt = nil
                return .none

            case .infoRequested:
                state.prompt = .info
                return .none

            case .missingReported:
                guard let missing = state.launchFolder else { return .none }
                return save(&state, to: nil, notice: .missing(missing))
            }
        }
    }

    private func save(_ state: inout State, to path: String?, notice: State.Notice? = nil) -> Effect<Action> {
        state.notice = notice ?? path.map(State.Notice.set)
        return LaunchFolder.save(path, to: state.$launchFolder, accountID: state.accountID, client: launchFolders)
    }
}
