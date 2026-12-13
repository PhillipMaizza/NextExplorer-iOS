import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI

/// The folder path along the bottom of the split view detail (iPad, an open iPhone Duo, the Mac
/// grid). It floats over the whole split view, sized to the detail column, rather than living in
/// the detail: an overlay on the detail's `NavigationStack` never renders on iOS 27, and a bar
/// carried by each screen slides away with every push instead of staying put.
struct SplitDetailBreadcrumb: View {
    let breadcrumb: SplitBreadcrumb?
    let onOpen: (MainTabFeature.Action) -> Void
    @AppStorage(AppStorageKeys.browseViewMode) private var browseViewModeRaw = FileListViewMode.list.rawValue

    private var shownBreadcrumb: SplitBreadcrumb? {
        guard BrowseBreadcrumbBarMetrics.isShown(browseViewModeRaw: browseViewModeRaw) else {
            return nil
        }
        return breadcrumb
    }

    var body: some View {
        ZStack {
            if let shownBreadcrumb {
                bar(for: shownBreadcrumb)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // The same step as the tab bar it stands in for: it leaves with the tab bar before the
        // circles slide in, and comes back with it after they slide out.
        .animation(DSMotion.selectModeStep, value: shownBreadcrumb == nil)
    }

    @ViewBuilder
    private func bar(for breadcrumb: SplitBreadcrumb) -> some View {
        switch breadcrumb.root {
        case let .favorite(title, path):
            // Anchored on the favorited folder (the first pushed screen) after a Favorites crumb:
            // browsing from a favorite stays inside that subtree.
            BrowseBreadcrumbBar(
                directoryPath: breadcrumb.directoryPath,
                rootTitle: title,
                rootPath: path,
                rootIcon: IconKit.folderFill,
                containerCrumb: .init(title: L10n.Favorites.navigationTitle, icon: IconKit.starFill)
            ) { path, title in
                onOpen(breadcrumb.openAction(path: path, title: title))
            }
        case let .receivedShare(title, path):
            BrowseBreadcrumbBar(
                directoryPath: breadcrumb.directoryPath,
                rootTitle: title,
                rootPath: path,
                rootIcon: IconKit.folderFill,
                containerCrumb: .init(title: L10n.Shared.sharedWithMe, icon: IconKit.link)
            ) { path, title in
                onOpen(breadcrumb.openAction(path: path, title: title))
            }
        case .browse:
            BrowseBreadcrumbBar(directoryPath: breadcrumb.directoryPath) { path, title in
                onOpen(breadcrumb.openAction(path: path, title: title))
            }
        }
    }
}

private enum PreviewSample {
    static let serverURL = SampleServer.url

    @MainActor
    static func breadcrumb(
        tab: MainTabFeature.Tab,
        pushed: [(path: String, title: String)]
    ) -> some View {
        var state = MainTabFeature.State(
            serverURL: serverURL,
            user: User.preview
        )
        state.selectedTab = tab
        for screen in pushed {
            let folder = BrowseFeature.State(serverURL: serverURL, directoryPath: screen.path, title: screen.title)
            switch tab {
            case .favorites: state.favorites.stack.path.append(folder)
            case .shared: state.sharedBrowse.path.append(folder)
            default: state.browse.path.append(folder)
            }
        }
        return SplitDetailBreadcrumb(breadcrumb: state.splitBreadcrumb) { _ in }
    }
}

#Preview("Browse, nested folder") {
    PreviewSample.breadcrumb(
        tab: .browse,
        pushed: [(SampleName.photos, SampleName.photos), ("Photos/Vacation", "Vacation")]
    )
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Browse, long path scrolls") {
    PreviewSample.breadcrumb(
        tab: .browse,
        pushed: [("Photos/Vacation/2024/Summer/Beach/Day one/Morning", "Morning")]
    )
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Inside a favorite") {
    PreviewSample.breadcrumb(
        tab: .favorites,
        pushed: [("Media/Photos", SampleName.photos), ("Media/Photos/2024", "2024")]
    )
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Inside a received share") {
    PreviewSample.breadcrumb(
        tab: .shared,
        pushed: [("share/e8B5cREF5E", "OnlyImg"), ("share/e8B5cREF5E/2024", "2024")]
    )
    .frame(maxHeight: .infinity, alignment: .bottom)
}

#Preview("Root: hidden") {
    PreviewSample.breadcrumb(tab: .browse, pushed: [])
        .frame(maxHeight: .infinity, alignment: .bottom)
}
