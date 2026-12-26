import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

public struct OfflinePinnedActions {
    var onShare: ((OfflinePinnedRoot) -> Void)?
    var onInfo: ((OfflinePinnedRoot) -> Void)?
    var onShowInFolder: ((OfflinePinnedRoot) -> Void)?
    var onRename: ((OfflinePinnedRoot) -> Void)?
    var launchFolder: (OfflinePinnedRoot) -> LaunchFolderOption? = { _ in nil }
    var onRemove: (String) -> Void = { _ in }

    public init(
        onShare: ((OfflinePinnedRoot) -> Void)? = nil,
        onInfo: ((OfflinePinnedRoot) -> Void)? = nil,
        onShowInFolder: ((OfflinePinnedRoot) -> Void)? = nil,
        onRename: ((OfflinePinnedRoot) -> Void)? = nil,
        launchFolder: @escaping (OfflinePinnedRoot) -> LaunchFolderOption? = { _ in nil },
        onRemove: @escaping (String) -> Void = { _ in }
    ) {
        self.onShare = onShare
        self.onInfo = onInfo
        self.onShowInFolder = onShowInFolder
        self.onRename = onRename
        self.launchFolder = launchFolder
        self.onRemove = onRemove
    }
}

struct OfflinePinnedMenu: View {
    let root: OfflinePinnedRoot
    let actions: OfflinePinnedActions

    @Environment(\.deviceNetwork) private var network

    var body: some View {
        if let onShare = actions.onShare, !root.isDirectory {
            entry(L10n.Common.share, .systemShare) { onShare(root) }
        }
        if let onInfo = actions.onInfo {
            entry(L10n.Browse.actionGetInfo, .getInfo) { onInfo(root) }
        }
        if let onShowInFolder = actions.onShowInFolder {
            entry(L10n.Browse.showInEnclosingFolder, .openLocation) { onShowInFolder(root) }
                .disabled(network == .disconnected)
        }
        if let onRename = actions.onRename {
            entry(L10n.Browse.actionRename, .rename) { onRename(root) }
        }
        if let launchFolder = actions.launchFolder(root) {
            let toggle = LaunchFolderToggle(isLaunchFolder: launchFolder.isLaunchFolder)
            RemovableMenuButton(title: toggle.title, icon: toggle.icon, isRemoval: false, action: launchFolder.onToggle)
        }
        RemovableMenuButton(
            title: OfflineBulkAction.remove.title,
            icon: OfflineBulkAction.remove.icon,
            isRemoval: true
        ) { actions.onRemove(root.path) }
    }

    private func entry(_ title: String, _ icon: MenuIcon, action: @escaping () -> Void) -> some View {
        RemovableMenuButton(title: title, icon: icon.image, isRemoval: false, action: action)
    }
}

@MainActor
private func filePreview(_ network: DeviceNetwork) -> some View {
    Menu(SampleName.notesText) {
        OfflinePinnedMenu(
            root: OfflinePinnedRoot(path: SampleName.notesText, isDirectory: false),
            actions: OfflinePinnedActions(
                onShare: { _ in },
                onInfo: { _ in },
                onShowInFolder: { _ in },
                onRename: { _ in }
            )
        )
    }
    .environment(\.deviceNetwork, network)
}

#Preview("File") {
    filePreview(.connected)
}

#Preview("File, no connection") {
    filePreview(.disconnected)
}
