import ComposableArchitecture
import CoreModels
import FilesClient
import FilesTransfers

@Reducer
public struct PreviewCoverFeature {
    @ObservableState
    public struct State: Equatable {
        @Presents var host: BrowseFeature.State?
    }

    public enum Action: Equatable, Sendable {
        case opened(BrowseFeature.State, item: FileItem)
        case viewSharesButtonTapped
        case closeRequested
        case host(PresentationAction<BrowseFeature.Action>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case downloadRequested([FileItem])
            case offlinePinRequested([FileItem])
            case offlineUnpinRequested(path: String)
            case saveRequested([DownloadSaveRequest])
            case goToSharedTab
            case hostSharesRequested
            case renamed
            case removed
        }
    }

    public var body: some ReducerOf<Self> {
        Reduce(reduceCover)
            .ifLet(\.$host, action: \.host) {
                BrowseFeature()
            }
    }

    func reduceCover(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .opened(host, item):
            state.host = host
            return .send(.host(.presented(.rowButtonTapped(item))))

        case .viewSharesButtonTapped:
            guard state.host?.hasOpenOfficeEditor != true else {
                return .merge(.send(.delegate(.goToSharedTab)), .send(.host(.presented(.previewDismissed))))
            }
            state.host = nil
            return .send(.delegate(.goToSharedTab))

        case .closeRequested:
            state.host = nil
            return .none

        case let .host(.presented(.delegate(delegate))):
            return reduceHostDelegate(&state, delegate)

        case .host, .delegate:
            return .none
        }
    }

    func reduceHostDelegate(_ state: inout State, _ delegate: BrowseFeature.Action.Delegate) -> Effect<Action> {
        switch delegate {
        case let .tab(.downloadRequested(items)):
            return .send(.delegate(.downloadRequested(items)))

        case let .tab(.offlinePinRequested(items)):
            return .send(.delegate(.offlinePinRequested(items)))

        case let .tab(.offlineUnpinRequested(path)):
            return .send(.delegate(.offlineUnpinRequested(path: path)))

        case let .tab(.saveRequested(requests)):
            return .send(.delegate(.saveRequested(requests)))

        case .tab(.goToSharedTab):
            return .send(.delegate(.hostSharesRequested))

        case .previewClosed:
            state.host = nil
            return .none

        case .renamed:
            return .send(.delegate(.renamed))

        case .removed:
            state.host = nil
            return .send(.delegate(.removed))

        case .openFolder, .openPath, .revealInFolder, .tab(.favoritesChanged), .tab(.favoritesRemoved),
             .tab(.launchFolderToggleRequested),
             .tab(.launchFolderInfoRequested), .tab(.uploadRequested),
             .directoryContentsChanged, .openDownloadsButtonTapped, .openTrashButtonTapped, .keptFolderEmptied,
             .contentsChanged, .listingAnswered, .serverFeaturesLoaded:
            return .none
        }
    }
}
