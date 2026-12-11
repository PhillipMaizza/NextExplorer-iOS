import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation

/// Shared helpers for the folder drill in navigation stack that `BrowseTabFeature` and
/// `FavoritesFeature` both host (a flat `StackState<BrowseFeature.State>`, one entry per
/// pushed subfolder). Centralises how a pushed browse screen is built.
enum BrowseReveal: Equatable, Sendable {
    case open(FileItem.ID)
    case select(FileItem.ID)

    var itemID: FileItem.ID {
        switch self {
        case let .open(id), let .select(id): id
        }
    }
}

enum BrowseNavigation {
    @discardableResult
    static func reveal(_ reveal: BrowseReveal, on stack: inout StackState<BrowseFeature.State>) -> Bool {
        guard let id = stack.ids.last else { return false }
        stack[id: id]?.reveal = reveal
        return true
    }

    /// A pushed screen for drilling into `item`.
    /// `isKeptOffline` marks a screen pushed from the Offline tab, which offers only what works on
    /// files kept on the device.
    static func screen(
        for item: FileItem,
        serverURL: URL,
        isKeptOffline: Bool = false,
        openedFrom opener: BrowseFeature.State? = nil
    ) -> BrowseFeature.State {
        var screen = BrowseFeature.State(serverURL: serverURL, directoryPath: item.id, title: item.name)
        screen.isKeptOffline = isKeptOffline
        screen.isShowingCachePaint = opener?.createdFolderIDs.contains(item.id) ?? false
        screen.serverFeatures = opener?.serverFeatures ?? []
        return screen
    }

    /// Reset the stack and jump straight to an arbitrary path (e.g. a deep search result).
    /// An empty path just clears back to the root. A folder already open in the stack is popped
    /// to as it is, since a fresh copy of it would never load.
    static func jump(
        to path: String,
        title: String,
        serverURL: URL,
        isKeptOffline: Bool = false,
        stack: inout StackState<BrowseFeature.State>
    ) {
        if let open = stack.ids.last(where: { stack[id: $0]?.directoryPath == path }) {
            stack.pop(to: open)
            return
        }
        stack.removeAll()
        guard !path.isEmpty else { return }
        var screen = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title)
        screen.isKeptOffline = isKeptOffline
        stack.append(screen)
    }

    /// Opens `path` on top of the folders already open, so Back returns to where the user was.
    /// A folder already open is popped to; the root is no screen, so going there clears the stack.
    static func push(
        to path: String,
        title: String,
        serverURL: URL,
        serverFeatures: BrowseFeature.State.ServerCapabilities = [],
        stack: inout StackState<BrowseFeature.State>
    ) {
        if let open = stack.ids.last(where: { stack[id: $0]?.directoryPath == path }) {
            stack.pop(to: open)
            return
        }
        guard !path.isEmpty else {
            stack.removeAll()
            return
        }
        var screen = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title)
        screen.serverFeatures = serverFeatures
        stack.append(screen)
    }
}

/// A folder stack with Finder style history: Back, Forward and Enclosing Folder. `BrowseTabFeature`
/// and `FavoritesFeature` both host one.
protocol BrowseHistoryState {
    var path: StackState<BrowseFeature.State> { get set }
    /// Folders left by going back, nearest last, so Forward (⌘]) can reopen them.
    var forwardStack: [BrowseFeature.State] { get set }
}

extension BrowseHistoryState {
    var canGoBack: Bool {
        !path.isEmpty
    }

    var canGoForward: Bool {
        !forwardStack.isEmpty
    }

    /// Back (⌘[): the visible folder leaves the stack, and Forward can reopen it.
    mutating func goBack() {
        guard let id = path.ids.last else { return }
        if let screen = path[id: id] {
            forwardStack.append(screen)
        }
        path.pop(from: id)
    }

    /// Forward (⌘]): reopens the folder last left by going back.
    mutating func goForward() {
        guard let screen = forwardStack.popLast() else { return }
        path.append(screen)
    }

    mutating func jump(to directoryPath: String, title: String, serverURL: URL) {
        let openIndex = directoryPath.isEmpty
            ? -1
            : path.ids.lastIndex { path[id: $0]?.directoryPath == directoryPath }
        guard let openIndex else {
            forwardStack = []
            BrowseNavigation.jump(to: directoryPath, title: title, serverURL: serverURL, stack: &path)
            return
        }
        guard path.ids.indices.contains(openIndex + 1) else { return }
        let firstLeft = path.ids[openIndex + 1]
        recordPop(from: firstLeft)
        path.pop(from: firstLeft)
    }

    /// Leaving with the toolbar's Back pops everything from `id` up; those levels can come back
    /// with Forward, the nearest first.
    mutating func recordPop(from id: StackElementID) {
        guard let start = path.ids.firstIndex(of: id) else { return }
        forwardStack.append(contentsOf: path.ids[start...].compactMap { path[id: $0] }.reversed())
    }

    /// Enclosing Folder (⌘↑): the folder that holds the visible one. Usually that is the screen
    /// under it, which makes this Back; after a jump straight to a deep folder (Go to Folder, a
    /// search result) the parent is opened in place instead. `isFirstScreenTop` says the bottom
    /// screen has no parent of its own here, as a favorite's folder in Favorites.
    mutating func goToEnclosingFolder(serverURL: URL, isFirstScreenTop: Bool = false) {
        guard let top = path.last else { return }
        let parent = ReceivedShareSpace.shareRoot(of: top.directoryPath) == top.directoryPath
            ? ""
            : (top.directoryPath as NSString).deletingLastPathComponent
        let below = path.count > 1 ? path[id: path.ids[path.ids.count - 2]] : nil
        if below?.directoryPath == parent || (path.count == 1 && (parent.isEmpty || isFirstScreenTop)) {
            goBack()
            return
        }
        forwardStack = []
        if parent.isEmpty {
            path.removeAll()
            return
        }
        path.removeLast()
        path.append(BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: parent,
            title: PersonalSpace.folderTitle(parent)
        ))
    }
}

extension BrowseTabFeature.State: BrowseHistoryState {}
extension FavoritesFeature.State: BrowseHistoryState {}
extension OfflineTabFeature.State: BrowseHistoryState {}
