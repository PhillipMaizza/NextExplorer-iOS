import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

extension MainTabFeature.State {
    /// The folder the split view detail's path bar names: the top screen of Browse or of a
    /// favorite. `nil` hides the bar: at a tab's root, in select mode (its toolbar takes the
    /// bottom), and on tabs without folders.
    var splitBreadcrumbPath: String? {
        let directoryPath: String
        let isSelecting: Bool
        switch selectedTab {
        case .browse:
            directoryPath = browse.currentDirectoryPath
            isSelecting = browse.path.last?.isSelecting ?? browse.root.isSelecting
        case .favorites:
            directoryPath = favorites.path.last?.directoryPath ?? ""
            isSelecting = favorites.path.last?.isSelecting ?? false
        case .shared:
            directoryPath = sharedBrowse.path.last?.directoryPath ?? ""
            isSelecting = sharedBrowse.path.last?.isSelecting ?? false
        case .downloads, .settings, .trash:
            return nil
        }
        return directoryPath.isEmpty || isSelecting ? nil : directoryPath
    }

    func receivedShareTitle(root: String) -> String {
        sharedBrowse.path.last?.shareName
            ?? shared.withMe.first { $0.receivedPath == root }?.itemName
            ?? sharedBrowse.path.first { $0.directoryPath == root }?.title
            ?? (root as NSString).lastPathComponent
    }
}

/// The folder path along the bottom of the split view detail (iPad, an open iPhone Duo, the Mac
/// grid). It floats over the whole split view, sized to the detail column, rather than living in
/// the detail: an overlay on the detail's `NavigationStack` never renders on iOS 27, and a bar
/// carried by each screen slides away with every push instead of staying put.
struct SplitDetailBreadcrumb: View {
    let store: StoreOf<MainTabFeature>
    @AppStorage(AppStorageKeys.browseViewMode) private var browseViewModeRaw = FileListViewMode.list.rawValue

    private var directoryPath: String? {
        guard BrowseBreadcrumbBarMetrics.isShown(browseViewModeRaw: browseViewModeRaw) else {
            return nil
        }
        return store.splitBreadcrumbPath
    }

    var body: some View {
        ZStack {
            if let directoryPath {
                bar(for: directoryPath)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // The same step as the tab bar it stands in for: it leaves with the tab bar before the
        // circles slide in, and comes back with it after they slide out.
        .animation(DSMotion.selectModeStep, value: directoryPath == nil)
    }

    @ViewBuilder
    private func bar(for directoryPath: String) -> some View {
        if store.selectedTab == .favorites {
            // Anchored on the favorited folder (the first pushed screen) after a Favorites crumb:
            // browsing from a favorite stays inside that subtree.
            BrowseBreadcrumbBar(
                directoryPath: directoryPath,
                rootTitle: store.favorites.path.first?.title ?? "",
                rootPath: store.favorites.path.first?.directoryPath ?? "",
                rootIcon: IconKit.folderFill,
                containerCrumb: .init(title: L10n.Favorites.navigationTitle, icon: IconKit.starFill)
            ) { path, title in
                store.send(.favorites(.navigateToDirectory(path: path, title: title)))
            }
        } else if let shareRoot = ReceivedShareSpace.shareRoot(of: directoryPath) {
            BrowseBreadcrumbBar(
                directoryPath: directoryPath,
                rootTitle: store.state.receivedShareTitle(root: shareRoot),
                rootPath: shareRoot,
                rootIcon: IconKit.folderFill,
                containerCrumb: .init(title: L10n.Shared.sharedWithMe, icon: IconKit.link)
            ) { path, title in
                if path.isEmpty {
                    store.send(.sharedWithMeRequested)
                } else {
                    store.send(.sharedBrowse(.navigateToDirectory(path: path, title: title)))
                }
            }
        } else {
            BrowseBreadcrumbBar(directoryPath: directoryPath) { path, title in
                store.send(.browse(.navigateToDirectory(path: path, title: title)))
            }
        }
    }
}

private enum PreviewSample {
    static let serverURL = URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/")

    @MainActor
    static func store(tab: MainTabFeature.Tab, pushed: [(path: String, title: String)]) -> StoreOf<MainTabFeature> {
        var state = MainTabFeature.State(
            serverURL: serverURL,
            user: User.preview
        )
        state.selectedTab = tab
        for screen in pushed {
            let folder = BrowseFeature.State(serverURL: serverURL, directoryPath: screen.path, title: screen.title)
            switch tab {
            case .favorites: state.favorites.path.append(folder)
            case .shared: state.sharedBrowse.path.append(folder)
            default: state.browse.path.append(folder)
            }
        }
        return Store(initialState: state) { MainTabFeature() }
    }
}

#Preview("Browse, nested folder") {
    SplitDetailBreadcrumb(store: PreviewSample.store(
        tab: .browse,
        pushed: [(SampleName.photos, SampleName.photos), ("Photos/Vacation", "Vacation")]
    ))
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Browse, long path scrolls") {
    SplitDetailBreadcrumb(store: PreviewSample.store(
        tab: .browse,
        pushed: [("Photos/Vacation/2024/Summer/Beach/Day one/Morning", "Morning")]
    ))
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Inside a favorite") {
    SplitDetailBreadcrumb(store: PreviewSample.store(
        tab: .favorites,
        pushed: [("Media/Photos", SampleName.photos), ("Media/Photos/2024", "2024")]
    ))
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Inside a received share") {
    SplitDetailBreadcrumb(store: PreviewSample.store(
        tab: .shared,
        pushed: [("share/e8B5cREF5E", "OnlyImg"), ("share/e8B5cREF5E/2024", "2024")]
    ))
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Root: hidden") {
    SplitDetailBreadcrumb(store: PreviewSample.store(tab: .browse, pushed: []))
        .frame(maxHeight: .infinity, alignment: .bottom)
}
