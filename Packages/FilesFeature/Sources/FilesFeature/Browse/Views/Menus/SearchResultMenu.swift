import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// What a search result offers on a long press (a right click on the Mac), as Finder's search
/// results do: open the hit, show the folder it lives in, copy its path. Browse rows and cells,
/// the Mac results table and Favorites search share it.
struct SearchResultMenu: View {
    let result: SearchResultItem
    let onOpen: () -> Void
    let onShowInFolder: () -> Void
    var launchFolder: LaunchFolderOption?

    var body: some View {
        MenuAction(L10n.Browse.open, result.outlineIcon, action: onOpen)
        SearchResultLocationMenu(result: result, onShowInFolder: onShowInFolder, launchFolder: launchFolder)
    }
}

struct SearchResultLocationMenu: View {
    let result: SearchResultItem
    let onShowInFolder: () -> Void
    var launchFolder: LaunchFolderOption?

    var body: some View {
        if result.isDirectory, let launchFolder {
            LaunchFolderMenuButton(
                toggle: LaunchFolderToggle(isLaunchFolder: launchFolder.isLaunchFolder),
                onToggle: launchFolder.onToggle
            )
        }
        MenuAction(L10n.Browse.showInEnclosingFolder, MenuIcon.openLocation.image, action: onShowInFolder)
        MenuAction(L10n.Browse.actionCopyPath, IconKit.textformat) { PlatformPasteboard.copy(result.id) }
    }
}

struct MacSearchHitMenu<FileActions: View>: View {
    let result: SearchResultItem
    let isInOpenFolder: Bool
    let onOpen: () -> Void
    let onInfo: () -> Void
    let onShowInFolder: () -> Void
    var launchFolder: LaunchFolderOption?
    @ViewBuilder let fileActions: () -> FileActions

    var body: some View {
        if isInOpenFolder {
            fileActions()
        } else {
            MenuAction(L10n.Browse.open, result.outlineIcon, action: onOpen)
            MenuAction(L10n.Browse.actionGetInfo, IconKit.info, action: onInfo)
        }
        Section {
            SearchResultLocationMenu(result: result, onShowInFolder: onShowInFolder, launchFolder: launchFolder)
        }
    }
}

extension SearchResultItem {
    /// The title of the folder the hit lives in: its own name, or the root's for a hit at the top.
    var enclosingFolderTitle: String {
        path.isEmpty ? L10n.Browse.navigationTitle : (path as NSString).lastPathComponent
    }
}

#Preview("File") {
    List {
        SearchResultMenu(
            result: SearchResultItem(name: SampleName.budgetXLSX, path: "Documents/Finance", kind: "file"),
            onOpen: {},
            onShowInFolder: {}
        )
    }
}

#Preview("Folder") {
    List {
        SearchResultMenu(
            result: SearchResultItem(name: "Trips", path: SampleName.photos, kind: "dir"),
            onOpen: {},
            onShowInFolder: {}
        )
    }
}
