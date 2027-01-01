import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import FilesTransfers
import FilesTrash
import Foundation
import Localization

/// Root of the Browse tab: the root folder listing plus a flat push stack of every
/// subfolder drilled into (all `BrowseFeature` instances, same type at every depth).
@Reducer
public struct BrowseTabFeature {
    @ObservableState
    public struct State: Equatable {
        public var root: BrowseFeature.State
        var path = StackState<BrowseFeature.State>()
        /// Folders left by going back, nearest last, so Forward (⌘]) can reopen them. Any
        /// other navigation clears it, as in Finder.
        var forwardStack: [BrowseFeature.State] = []
        /// The trash, pushed over the root from its row or a delete's Open Trash.
        @Presents var trash: TrashFeature.State?
        var inspectorLeftOpenPaths: Set<String> = []
        var showsRoot = true

        var pendingLaunchFolder: String?

        init(serverURL: URL, isAdmin: Bool = false, showsRoot: Bool = true, launchFolder: String? = nil) {
            root = BrowseFeature.State(serverURL: serverURL, directoryPath: "", title: L10n.Browse.navigationTitle)
            root.$isAdmin.withLock { $0 = isAdmin }
            self.showsRoot = showsRoot
            guard let launchFolder else { return }
            path = StackState(LaunchFolder.screens(for: launchFolder, serverURL: serverURL))
            pendingLaunchFolder = path.last?.directoryPath
        }
    }

    public enum Action: Equatable, Sendable {
        case root(BrowseFeature.Action)
        case path(StackActionOf<BrowseFeature>)
        case directoryOpenRequested(path: String, title: String)
        /// A search hit: opens the folder (or the one holding the file, then selects and opens it) on top
        /// of the folders already open, so Back returns to the previous one.
        case navigateToItem(folder: String, title: String, revealing: String?)
        case goToPath(String)
        /// Refetches the root folder and every pushed subfolder currently on the live
        /// navigation stack: sent when the app becomes active again after being backgrounded.
        case pathStackRefreshRequested
        /// Refetches only the screens (root or pushed) whose `directoryPath` equals `path`.
        /// Sent after an upload finishes so just the affected folder reloads.
        case refreshDirectory(path: String)
        /// Menu bar commands: act on whichever folder is on screen (the top of the stack, or
        /// the root when nothing is pushed).
        case refreshVisibleFolder
        /// A keyboard command on the selection of the folder on screen (iPad Edit menu).
        case commandInVisibleFolder(FolderCommand)
        case newFolderInVisibleFolder
        case newFileInVisibleFolder
        /// Mac ⌘[: leave the visible folder for the screen under it.
        case pathCleared
        case goBack
        case inspectorClosedForBack(StackElementID)
        /// Mac ⌘↑: open the folder that contains the visible one.
        case goToEnclosingFolder
        /// Mac ⌘]: reopen the folder last left by going back.
        case goForward
        /// A download landed: recompute the "available offline" badges on every live screen.
        case offlineAvailabilityChanged
        /// Files another app shared in, handed to the topmost screen.
        case receiveSharedFiles([URL])
        /// Opens the trash: pushed over the root on iPhone and iPad, the sidebar's Trash on the Mac.
        case openTrash
        case trashPushed
        case trash(PresentationAction<TrashFeature.Action>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case favoritesChanged
            case openDownloadsButtonTapped
            case goToSharedTab
            case openSharedWithMe
            case openOutsideShare(path: String, title: String)
            case uploadRequested([PendingUpload])
            case downloadRequested([FileItem])
            case offlinePinRequested([FileItem])
            case offlineUnpinRequested(path: String)
            case saveRequested([DownloadSaveRequest])
            /// Mac: the trash lives in the sidebar, outside this tab.
            case openTrashButtonTapped
            case launchFolderMissing
            case launchFolderToggleRequested(path: String)
            case launchFolderInfoRequested
        }
    }

    @Dependency(\.continuousClock) var clock
    @Dependency(\.filesClient) var filesClient

    private enum CancelID {
        case goToPath, pushTrash
    }

    private enum Constants {
        static let trashPushDelay: Duration = .milliseconds(350)
    }

    init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.root, action: \.root) {
            BrowseFeature()
        }
        Reduce { state, action in
            switch action {
            case .pathCleared:
                state.path.removeAll()
                return .none

            case .goBack:
                return goBackOneScreen(&state)

            case let .inspectorClosedForBack(id):
                guard state.trash == nil, state.path.ids.last == id else { return .none }
                state.goBack()
                return .none

            case .goToEnclosingFolder:
                if state.isAtReceivedShareRoot {
                    state.goBack()
                    return .send(.delegate(.openSharedWithMe))
                }
                state.goToEnclosingFolder(serverURL: state.root.serverURL)
                return .none

            case .refreshVisibleFolder:
                return Self.sendToVisibleFolder(state, .refreshButtonTapped)

            case let .commandInVisibleFolder(command):
                return runCommand(command, in: state)

            case .newFolderInVisibleFolder:
                // Mirrors the UI: the account root is not a writable folder.
                guard let id = state.path.ids.last,
                      state.path[id: id]?.directoryPath.isEmpty == false
                else { return .none }
                return .send(.path(.element(id: id, action: .newFolderButtonTapped)))

            case .newFileInVisibleFolder:
                guard let id = state.path.ids.last,
                      state.path[id: id]?.directoryPath.isEmpty == false
                else { return .none }
                return .send(.path(.element(id: id, action: .newFileButtonTapped)))

            case .goForward:
                state.goForward()
                return .none

            case let .path(.popFrom(id)):
                state.recordPop(from: id)
                return .none

            case let .root(.serverFeaturesResponse(features)):
                for id in state.path.ids {
                    state.path[id: id]?.adoptServerFeatures(features)
                }
                for index in state.forwardStack.indices {
                    state.forwardStack[index].adoptServerFeatures(features)
                }
                return .none

            case let .root(.delegate(.openFolder(item))):
                state.forwardStack = []
                state.path.append(BrowseNavigation.screen(
                    for: item,
                    serverURL: state.root.serverURL,
                    openedFrom: state.root
                ))
                return .none

            case let .root(.delegate(.openPath(path, title))):
                return .send(.directoryOpenRequested(path: path, title: title))

            case let .root(.delegate(.revealInFolder(path, title, itemID))),
                 let .path(.element(id: _, action: .delegate(.revealInFolder(path, title, itemID)))):
                state.forwardStack = []
                BrowseNavigation.push(to: path, title: title, serverURL: state.root.serverURL, stack: &state.path)
                state.reveal(.select(itemID))
                return .none

            case let .root(.delegate(.launchFolderToggleRequested(path))),
                 let .path(.element(id: _, action: .delegate(.launchFolderToggleRequested(path)))):
                return .send(.delegate(.launchFolderToggleRequested(path: path)))

            case .root(.delegate(.launchFolderInfoRequested)),
                 .path(.element(id: _, action: .delegate(.launchFolderInfoRequested))):
                return .send(.delegate(.launchFolderInfoRequested))

            case .root(.delegate(.favoritesChanged)):
                return .send(.delegate(.favoritesChanged))

            case .root(.delegate(.directoryContentsChanged)),
                 .path(.element(id: _, action: .delegate(.directoryContentsChanged))):
                return .send(.pathStackRefreshRequested)

            case let .receiveSharedFiles(urls):
                return Self.sendToVisibleFolder(state, .uploads(.receiveSharedFiles(urls)))

            case .root(.delegate(.openDownloadsButtonTapped)):
                return .send(.delegate(.openDownloadsButtonTapped))

            case .root(.delegate(.goToSharedTab)),
                 .path(.element(id: _, action: .delegate(.goToSharedTab))):
                return .send(.delegate(.goToSharedTab))

            case let .root(.delegate(.uploadRequested(files))),
                 let .path(.element(id: _, action: .delegate(.uploadRequested(files)))):
                return .send(.delegate(.uploadRequested(files)))

            case let .root(.delegate(.downloadRequested(items))),
                 let .path(.element(id: _, action: .delegate(.downloadRequested(items)))):
                return .send(.delegate(.downloadRequested(items)))

            case let .root(.delegate(.offlinePinRequested(items))),
                 let .path(.element(id: _, action: .delegate(.offlinePinRequested(items)))):
                return .send(.delegate(.offlinePinRequested(items)))

            case let .root(.delegate(.offlineUnpinRequested(path))),
                 let .path(.element(id: _, action: .delegate(.offlineUnpinRequested(path)))):
                return .send(.delegate(.offlineUnpinRequested(path: path)))

            case let .root(.delegate(.saveRequested(requests))),
                 let .path(.element(id: _, action: .delegate(.saveRequested(requests)))):
                return .send(.delegate(.saveRequested(requests)))

            case .root(.delegate(.openTrashButtonTapped)), .path(.element(
                id: _,
                action: .delegate(.openTrashButtonTapped)
            )):
                return .send(.openTrash)

            case .openTrash:
                #if os(macOS)
                    return .send(.delegate(.openTrashButtonTapped))
                #else
                    state.forwardStack = []
                    guard !state.path.isEmpty else {
                        state.trash = TrashFeature.State(serverURL: state.root.serverURL)
                        return .none
                    }
                    state.path.removeAll()
                    return .run { [clock] send in
                        try await clock.sleep(for: Constants.trashPushDelay)
                        await send(.trashPushed)
                    }
                    .cancellable(id: CancelID.pushTrash, cancelInFlight: true)
                #endif

            case .trashPushed:
                state.trash = TrashFeature.State(serverURL: state.root.serverURL)
                return .none

            case let .trash(.presented(.delegate(.openPath(path, title)))):
                state.trash = nil
                return .send(.directoryOpenRequested(path: path, title: title))

            case .trash(.presented(.delegate(.restored))):
                return .send(.pathStackRefreshRequested)

            case .trash:
                return .none

            case .offlineAvailabilityChanged:
                return .merge(
                    (state.showsRoot ? [.send(.root(.offlineAvailabilityRequested))] : [])
                        + state.path.ids.map { .send(.path(.element(id: $0, action: .offlineAvailabilityRequested))) }
                )

            case let .path(.element(id: id, action: .delegate(.openFolder(item)))):
                state.forwardStack = []
                state.path.append(BrowseNavigation.screen(
                    for: item,
                    serverURL: state.root.serverURL,
                    openedFrom: state.path[id: id]
                ))
                return .none

            case let .path(.element(id: _, action: .delegate(.openPath(path, title)))):
                return .send(.directoryOpenRequested(path: path, title: title))

            case .path(.element(id: _, action: .delegate(.favoritesChanged))):
                return .send(.delegate(.favoritesChanged))

            case .path(.element(id: _, action: .delegate(.openDownloadsButtonTapped))):
                return .send(.delegate(.openDownloadsButtonTapped))

            case let .directoryOpenRequested(path, _) where path == PersonalSpace.receivedSharesRootPath:
                return .send(.delegate(.openSharedWithMe))

            case let .directoryOpenRequested(path, title) where state.isInReceivedShare
                && PersonalSpace.receivedShareRoot(of: path) == nil:
                return .send(.delegate(.openOutsideShare(path: path, title: title)))

            case let .path(.element(id, action: .delegate(.listingAnswered(answer))))
                where state.isOpeningLaunchFolder(id):
                guard answer == .notFound else {
                    state.pendingLaunchFolder = nil
                    return askRootForFeatures(state)
                }
                state.path.pop(from: id)
                state.pendingLaunchFolder = nil
                let missing = Effect<Action>.send(.delegate(.launchFolderMissing))
                guard let parentID = state.path.ids.last, let parent = state.path[id: parentID] else { return missing }
                switch parent.phase {
                case .loaded:
                    return .merge(missing, askRootForFeatures(state))
                case .failed:
                    state.pendingLaunchFolder = parent.directoryPath
                    return .merge(missing, .send(.path(.element(id: parentID, action: .refreshButtonTapped))))
                case .idle, .loading:
                    state.pendingLaunchFolder = parent.directoryPath
                    return missing
                }

            case let .directoryOpenRequested(path, title):
                state.jump(to: path, title: title)
                return .none

            case let .navigateToItem(folder, title, itemID):
                state.forwardStack = []
                BrowseNavigation.push(to: folder, title: title, serverURL: state.root.serverURL, stack: &state.path)
                guard let itemID else { return .none }
                state.reveal(.open(itemID))
                return .none

            case let .goToPath(path):
                let serverURL = state.root.serverURL
                return .run { [filesClient] send in
                    let metadata = try? await filesClient.fetchMetadata(serverURL, path)
                    await send(Self.navigation(toGoToPath: path, metadata: metadata))
                }
                .cancellable(id: CancelID.goToPath, cancelInFlight: true)

            case .pathStackRefreshRequested:
                return .merge(
                    (state.showsRoot ? [.send(.root(.refreshButtonTapped))] : [])
                        + state.path.ids.map { .send(.path(.element(id: $0, action: .refreshButtonTapped))) }
                )

            case let .refreshDirectory(path):
                var effects: [Effect<Action>] = []
                if state.root.directoryPath == path {
                    effects.append(.send(.root(.refreshButtonTapped)))
                }
                for id in state.path.ids where state.path[id: id]?.directoryPath == path {
                    effects.append(.send(.path(.element(id: id, action: .refreshButtonTapped))))
                }
                return .merge(effects)

            case .root, .path, .delegate:
                return .none
            }
        }
        .forEach(\.path, action: \.path) {
            BrowseFeature()
        }
        .ifLet(\.$trash, action: \.trash) {
            TrashFeature()
        }
        .onChange(of: \.visibleInspector) { old, new in
            Reduce { state, _ in
                guard old.screenID != new.screenID else { return .none }
                let isDeeper = new.directoryPath != old.directoryPath
                    && (old.directoryPath.isEmpty || new.directoryPath.hasPrefix(old.directoryPath + "/"))
                if isDeeper, old.isOpen {
                    state.inspectorLeftOpenPaths.insert(old.directoryPath)
                }
                let wasLeftOpen = state.inspectorLeftOpenPaths.remove(new.directoryPath) != nil
                return Self.carryInspector(state, from: old, to: new, isBackAllowed: wasLeftOpen)
            }
        }
        .ignoringLateActions { state, action in
            guard case .trash(.presented) = action else { return false }
            return state.trash == nil
        }
    }
}

private extension BrowseTabFeature.State {
    mutating func jump(to path: String, title: String) {
        inspectorLeftOpenPaths = []
        jump(to: path, title: title, serverURL: root.serverURL)
    }

    mutating func reveal(_ reveal: BrowseReveal) {
        guard !BrowseNavigation.reveal(reveal, on: &path) else { return }
        root.reveal = reveal
    }
}
