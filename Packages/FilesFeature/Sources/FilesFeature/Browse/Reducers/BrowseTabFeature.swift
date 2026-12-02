import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

/// Root of the Browse tab: the root folder listing plus a flat push stack of every
/// subfolder drilled into (all `BrowseFeature` instances, same type at every depth).
@Reducer
public struct BrowseTabFeature {
    @ObservableState
    public struct State: Equatable {
        public var root: BrowseFeature.State
        public var path = StackState<BrowseFeature.State>()
        /// Folders left by going back, nearest last, so Forward (⌘]) can reopen them. Any
        /// other navigation clears it, as in Finder.
        public var forwardStack: [BrowseFeature.State] = []
        /// The trash, pushed over the root from its row or a delete's Open Trash.
        @Presents public var trash: TrashFeature.State?
        var inspectorLeftOpenPaths: Set<String> = []
        var showsRoot = true

        public var pendingLaunchFolder: String?

        public init(serverURL: URL, isAdmin: Bool = false, showsRoot: Bool = true, launchFolder: String? = nil) {
            root = BrowseFeature.State(serverURL: serverURL, directoryPath: "", title: L10n.Browse.navigationTitle)
            root.$isAdmin.withLock { $0 = isAdmin }
            self.showsRoot = showsRoot
            guard let launchFolder else { return }
            path = StackState(LaunchFolder.screens(for: launchFolder, serverURL: serverURL))
            pendingLaunchFolder = path.last?.directoryPath
        }

        func isOpeningLaunchFolder(_ id: StackElementID) -> Bool {
            pendingLaunchFolder != nil && path[id: id]?.directoryPath == pendingLaunchFolder
        }

        /// The server path of the folder on screen; empty at the volume root.
        public var currentDirectoryPath: String {
            visibleFolder.directoryPath
        }

        var canGoBackFromScreen: Bool {
            trash != nil || canGoBack
        }

        var isInReceivedShare: Bool {
            path.first.map { ReceivedShareSpace.shareRoot(of: $0.directoryPath) != nil } ?? false
        }

        var isAtReceivedShareRoot: Bool {
            guard trash == nil, path.count == 1, let top = path.last else { return false }
            return ReceivedShareSpace.shareRoot(of: top.directoryPath) == top.directoryPath
        }

        /// The folder on screen: the top of the stack, or the root when nothing is pushed.
        var visibleFolder: BrowseFeature.State {
            path.last ?? root
        }

        var backDestinationPath: String {
            path.ids.dropLast().last.flatMap { path[id: $0]?.directoryPath } ?? root.directoryPath
        }

        var visibleInspector: VisibleInspector {
            VisibleInspector(
                screenID: path.ids.last,
                directoryPath: visibleFolder.directoryPath,
                isOpen: visibleFolder.isInspectorOpen
            )
        }
    }

    struct VisibleInspector: Equatable {
        let screenID: StackElementID?
        let directoryPath: String
        let isOpen: Bool
    }

    public enum Action: Equatable, Sendable {
        case root(BrowseFeature.Action)
        case path(StackActionOf<BrowseFeature>)
        case navigateToDirectory(path: String, title: String)
        /// A search hit: opens the folder (or the one holding the file, then selects and opens it) on top
        /// of the folders already open, so Back returns to the previous one.
        case navigateToItem(folder: String, title: String, revealing: String?)
        case goToPath(String)
        /// Refetches the root folder and every pushed subfolder currently on the live
        /// navigation stack: sent when the app becomes active again after being backgrounded.
        case syncPathStack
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
        case trash(PresentationAction<TrashFeature.Action>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case favoritesChanged
            case openDownloadsTapped
            case goToSharedTab
            case openSharedWithMe
            case openOutsideShare(path: String, title: String)
            case uploadRequested([PendingUpload])
            case downloadRequested([FileItem])
            case offlinePinRequested([FileItem])
            case offlineUnpinRequested(path: String)
            case saveRequested([DownloadSaveRequest])
            /// Mac: the trash lives in the sidebar, outside this tab.
            case openTrashTapped
            case launchFolderMissing
        }
    }

    /// What the iPad Edit menu does to the visible folder's selection.
    public enum FolderCommand: Equatable, Sendable {
        case cut
        case copy
        case paste(keepItemsAfterCopy: Bool)
        case delete
        /// Selects every item, entering select mode first when it is not on.
        case selectAll
        case closeInspector
    }

    @Dependency(\.continuousClock) var clock
    @Dependency(\.filesClient) var filesClient

    private enum CancelID {
        case goToPath
    }

    public init() {}

    static func navigation(toGoToPath path: String, metadata: FileMetadata?) -> Action {
        guard let metadata else {
            return .navigateToItem(folder: path, title: PersonalSpace.folderTitle(path), revealing: nil)
        }
        guard !metadata.isDirectory else {
            return .navigateToItem(
                folder: metadata.path,
                title: PersonalSpace.folderTitle(metadata.path),
                revealing: nil
            )
        }
        let folder = (metadata.path as NSString).deletingLastPathComponent
        return .navigateToItem(folder: folder, title: PersonalSpace.folderTitle(folder), revealing: metadata.path)
    }

    public var body: some ReducerOf<Self> {
        Scope(state: \.root, action: \.root) {
            BrowseFeature()
        }
        Reduce { state, action in
            switch action {
            case .goBack:
                if state.trash != nil {
                    state.trash = nil
                    return .none
                }
                #if os(macOS)
                    if let id = state.path.ids.last, state.path[id: id]?.isInspectorOpen == true,
                       !state.inspectorLeftOpenPaths.contains(state.backDestinationPath)
                    {
                        let clock = clock
                        return .run { send in
                            await send(.path(.element(id: id, action: .infoDismissed)), animation: DSMotion.quickFade)
                            try await clock.sleep(for: .seconds(DSMotion.quickFadeDuration))
                            await send(.inspectorClosedForBack(id))
                        }
                    }
                #endif
                if state.isAtReceivedShareRoot {
                    state.goBack()
                    return .send(.delegate(.openSharedWithMe))
                }
                state.goBack()
                return .none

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
                switch command {
                case .cut:
                    return Self.sendToVisibleFolder(state, .cutSelectionTapped)
                case .copy:
                    return Self.sendToVisibleFolder(state, .copySelectionTapped)
                case let .paste(keepItemsAfterCopy):
                    return Self.sendToVisibleFolder(state, .pasteTapped(keepItemsAfterCopy: keepItemsAfterCopy))
                case .delete:
                    return Self.sendToVisibleFolder(state, .deleteSelectionTapped)
                case .selectAll:
                    let folder = state.visibleFolder
                    let selectAll = Self.sendToVisibleFolder(state, .selectAllTapped)
                    if folder.isSelecting {
                        return selectAll
                    }
                    // As the Select button: a folder with nothing to select stays out of select mode.
                    guard folder.canSelectItems else { return .none }
                    return .concatenate(Self.sendToVisibleFolder(state, .selectModeToggled), selectAll)
                case .closeInspector:
                    return Self.sendToVisibleFolder(state, .infoDismissed)
                }

            case .newFolderInVisibleFolder:
                // Mirrors the UI: the account root is not a writable folder.
                guard let id = state.path.ids.last,
                      state.path[id: id]?.directoryPath.isEmpty == false
                else { return .none }
                return .send(.path(.element(id: id, action: .newFolderTapped)))

            case .newFileInVisibleFolder:
                guard let id = state.path.ids.last,
                      state.path[id: id]?.directoryPath.isEmpty == false
                else { return .none }
                return .send(.path(.element(id: id, action: .newFileTapped)))

            case .goForward:
                state.goForward()
                return .none

            case let .path(.popFrom(id)):
                state.recordPop(from: id)
                return .none

            case let .root(.serverFeaturesResponse(features)):
                for id in state.path.ids {
                    state.path[id: id]?.adoptExtensions(from: features)
                }
                for index in state.forwardStack.indices {
                    state.forwardStack[index].adoptExtensions(from: features)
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
                return .send(.navigateToDirectory(path: path, title: title))

            case let .root(.delegate(.revealInFolder(path, title, itemID))),
                 let .path(.element(id: _, action: .delegate(.revealInFolder(path, title, itemID)))):
                state.forwardStack = []
                BrowseNavigation.push(to: path, title: title, serverURL: state.root.serverURL, stack: &state.path)
                state.reveal(.select(itemID))
                return .none

            case .root(.delegate(.favoritesChanged)):
                return .send(.delegate(.favoritesChanged))

            case .root(.delegate(.directoryContentsChanged)),
                 .path(.element(id: _, action: .delegate(.directoryContentsChanged))):
                return .send(.syncPathStack)

            case let .receiveSharedFiles(urls):
                return Self.sendToVisibleFolder(state, .receiveSharedFiles(urls))

            case .root(.delegate(.openDownloadsTapped)):
                return .send(.delegate(.openDownloadsTapped))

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

            case .root(.delegate(.openTrashTapped)), .path(.element(id: _, action: .delegate(.openTrashTapped))):
                return .send(.openTrash)

            case .openTrash:
                #if os(macOS)
                    return .send(.delegate(.openTrashTapped))
                #else
                    state.forwardStack = []
                    state.path.removeAll()
                    state.trash = TrashFeature.State(serverURL: state.root.serverURL)
                    return .none
                #endif

            case let .trash(.presented(.delegate(.openPath(path, title)))):
                state.trash = nil
                return .send(.navigateToDirectory(path: path, title: title))

            case .trash(.presented(.delegate(.restored))):
                return .send(.syncPathStack)

            case .trash:
                return .none

            case .offlineAvailabilityChanged:
                return .merge(
                    (state.showsRoot ? [.send(.root(.computeOfflineAvailability))] : [])
                        + state.path.ids.map { .send(.path(.element(id: $0, action: .computeOfflineAvailability))) }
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
                return .send(.navigateToDirectory(path: path, title: title))

            case .path(.element(id: _, action: .delegate(.favoritesChanged))):
                return .send(.delegate(.favoritesChanged))

            case .path(.element(id: _, action: .delegate(.openDownloadsTapped))):
                return .send(.delegate(.openDownloadsTapped))

            case let .navigateToDirectory(path, _) where path == ReceivedShareSpace.rootPath:
                return .send(.delegate(.openSharedWithMe))

            case let .navigateToDirectory(path, title) where state.isInReceivedShare
                && ReceivedShareSpace.shareRoot(of: path) == nil:
                return .send(.delegate(.openOutsideShare(path: path, title: title)))

            case let .path(.element(id, action: .itemsResponse(result))) where state.isOpeningLaunchFolder(id):
                guard case let .failure(error) = result, error.isNotFound else {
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

            case let .navigateToDirectory(path, title):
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

            case .syncPathStack:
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
    }

    private static func carryInspector(
        _ state: State,
        from old: VisibleInspector,
        to new: VisibleInspector,
        isBackAllowed: Bool
    ) -> Effect<Action> {
        #if os(macOS)
            guard old.isOpen, !new.isOpen else { return .none }
            var effects: [Effect<Action>] = []
            if let cameFrom = state.visibleFolder.items[id: old.directoryPath] {
                guard isBackAllowed else { return .none }
                effects.append(sendToVisibleFolder(state, .tableSelectionChanged([cameFrom.id])))
                effects.append(sendToVisibleFolder(state, .infoTapped(cameFrom)))
            } else if let entered = ([state.root] + Array(state.path))
                .lazy
                .compactMap({ $0.items[id: new.directoryPath] })
                .first
            {
                effects.append(sendToVisibleFolder(state, .infoTapped(entered)))
            }
            if new.screenID != nil, state.root.isInspectorOpen {
                effects.append(.send(.root(.infoDismissed)))
            }
            for id in state.path.ids.dropLast() where state.path[id: id]?.isInspectorOpen == true {
                effects.append(.send(.path(.element(id: id, action: .infoDismissed))))
            }
            return .concatenate(effects)
        #else
            return .none
        #endif
    }

    private static func sendToVisibleFolder(_ state: State, _ action: BrowseFeature.Action) -> Effect<Action> {
        if let id = state.path.ids.last {
            return .send(.path(.element(id: id, action: action)))
        }
        return .send(.root(action))
    }

    private func askRootForFeatures(_ state: State) -> Effect<Action> {
        let serverURL = state.root.serverURL
        let filesClient = filesClient
        return .run { send in
            guard let features = try? await filesClient.serverFeatures(serverURL) else { return }
            await send(.root(.serverFeaturesResponse(features)))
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
