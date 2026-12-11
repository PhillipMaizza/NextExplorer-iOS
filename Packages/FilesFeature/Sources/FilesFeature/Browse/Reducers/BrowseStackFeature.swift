import ComposableArchitecture
import CoreModels
import Foundation

@Reducer
public struct BrowseStackFeature {
    public enum Origin: Equatable, Sendable {
        case favorites
        case offline
    }

    public struct State: Equatable, BrowseHistoryState {
        public var path = StackState<BrowseFeature.State>()
        public var forwardStack: [BrowseFeature.State] = []
        let serverURL: URL?
        let origin: Origin
    }

    public enum Action: Equatable, Sendable {
        case path(StackActionOf<BrowseFeature>)
        case folderPushed(path: String, title: String)
        case folderPushedAndRevealed(path: String, title: String, itemID: FileItem.ID)
        case folderRevealed(path: String, title: String, itemID: FileItem.ID)
        case folderJumped(path: String, title: String)
        case goBack
        case goForward
        case goToEnclosingFolder
        case refreshAllRequested
        case refreshRequested(path: String)
        case offlineAvailabilityRequested
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case browse(BrowseFeature.Action.Delegate)
        }
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceStack)
            .forEach(\.path, action: \.path) {
                BrowseFeature()
            }
    }

    func reduceStack(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .folderPushed(path, title):
            state.push(path, title: title, revealing: nil)
            return .none

        case let .folderPushedAndRevealed(path, title, itemID):
            state.push(path, title: title, revealing: itemID)
            return .none

        case let .folderRevealed(path, title, itemID):
            state.reveal(path, title: title, itemID: itemID)
            return .none

        case let .folderJumped(path, title):
            state.jumpToFolder(path, title: title)
            return .none

        case .goBack:
            state.goBack()
            return .none

        case .goForward:
            state.goForward()
            return .none

        case .goToEnclosingFolder:
            guard let serverURL = state.serverURL else { return .none }
            state.goToEnclosingFolder(serverURL: serverURL, isFirstScreenTop: state.origin == .favorites)
            return .none

        case .refreshAllRequested:
            return state.broadcast(.refreshButtonTapped)

        case let .refreshRequested(path):
            return state.broadcast(.refreshButtonTapped) { $0.directoryPath == path }

        case .offlineAvailabilityRequested:
            return state.broadcast(.offlineAvailabilityRequested)

        case let .path(.popFrom(id)):
            state.recordToolbarBack(from: id)
            return .none

        case let .path(.element(id: id, action: .delegate(delegate))):
            return reduceElementDelegate(&state, id: id, delegate)

        case .path, .delegate:
            return .none
        }
    }

    func reduceElementDelegate(
        _ state: inout State,
        id: StackElementID,
        _ delegate: BrowseFeature.Action.Delegate
    ) -> Effect<Action> {
        switch delegate {
        case let .openFolder(item):
            state.open(item, from: id)
            return .none

        case let .openPath(path, title):
            return .send(.folderJumped(path: path, title: title))

        case let .revealInFolder(path, title, itemID):
            switch state.origin {
            case .favorites:
                return .send(.folderRevealed(path: path, title: title, itemID: itemID))
            case .offline:
                return .none
            }

        case .directoryContentsChanged:
            return .send(.refreshAllRequested)

        case let .keptFolderEmptied(removedPaths):
            switch state.origin {
            case .favorites:
                return .none
            case .offline:
                state.path.pop(from: id)
                return state.broadcast(.keptItemsRemoved(paths: removedPaths))
            }

        case .openDownloadsTapped:
            switch state.origin {
            case .favorites:
                return .send(.delegate(.browse(delegate)))
            case .offline:
                return .none
            }

        case .favoritesChanged, .uploadRequested, .downloadRequested, .offlinePinRequested,
             .offlineUnpinRequested, .saveRequested, .openTrashTapped, .goToSharedTab:
            return .send(.delegate(.browse(delegate)))

        case .previewClosed, .renamed, .removed, .contentsChanged, .listingAnswered:
            return .none
        }
    }
}

extension BrowseStackFeature.State {
    func broadcast(
        _ action: BrowseFeature.Action,
        where matches: (BrowseFeature.State) -> Bool = { _ in true }
    ) -> Effect<BrowseStackFeature.Action> {
        .merge(path.ids.filter { path[id: $0].map(matches) == true }.map {
            .send(.path(.element(id: $0, action: action)))
        })
    }

    mutating func recordToolbarBack(from id: StackElementID) {
        switch origin {
        case .favorites:
            recordPop(from: id)
        case .offline:
            break
        }
    }

    mutating func push(_ path: String, title: String, revealing itemID: FileItem.ID?) {
        guard let serverURL else { return }
        forwardStack = []
        self.path.append(BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title))
        if let itemID {
            BrowseNavigation.reveal(.select(itemID), on: &self.path)
        }
    }

    mutating func reveal(_ directoryPath: String, title: String, itemID: FileItem.ID) {
        guard let serverURL else { return }
        forwardStack = []
        BrowseNavigation.push(to: directoryPath, title: title, serverURL: serverURL, stack: &path)
        BrowseNavigation.reveal(.select(itemID), on: &path)
    }

    mutating func jumpToFolder(_ directoryPath: String, title: String) {
        guard let serverURL else { return }
        switch origin {
        case .favorites:
            jump(to: directoryPath, title: title, serverURL: serverURL)
        case .offline:
            forwardStack = []
            BrowseNavigation.jump(
                to: directoryPath,
                title: title,
                serverURL: serverURL,
                isKeptOffline: true,
                stack: &path
            )
        }
    }

    mutating func open(_ item: FileItem, from id: StackElementID) {
        guard let serverURL else { return }
        forwardStack = []
        switch origin {
        case .favorites:
            path.append(BrowseNavigation.screen(for: item, serverURL: serverURL, openedFrom: path[id: id]))
        case .offline:
            path.append(BrowseNavigation.screen(for: item, serverURL: serverURL, isKeptOffline: true))
        }
    }
}
