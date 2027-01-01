import CoreModels
import FilesSettings
import FilesSupport

struct FileItemActions: Equatable {
    var canDownload = false
    var canKeepOffline = false
    var canExport = false
    var canRename = false
    var canEditText = false
    var canEditPermissions = false
    var canCopy = false
    var canDuplicate = false
    var canMove = false
    var canCompress = false
    var canExtract = false
    var extractNeedsServer: String?
    var canShare = false
    var canDelete = false

    var hasOrganizeActions: Bool {
        canRename || canDuplicate || canMove || canCopy || canCompress || canExtract || extractNeedsServer != nil
    }
}

extension BrowseFeature.State {
    func actions(for item: FileItem) -> FileItemActions {
        actions(for: [item])
    }

    func actions(for picked: [FileItem]) -> FileItemActions {
        if isSelecting, isSearching, picked.contains(where: { items[id: $0.id] == nil }) {
            return searchHitActions(for: picked)
        }
        guard let first = picked.first, let access, picked.allSatisfy({ self.access(for: $0) != nil }) else {
            return FileItemActions()
        }
        let isOnServer = !shouldShowDeviceContent
        let isListed = picked.allSatisfy { items[id: $0.id] != nil }
        let isRoot = directoryPath.isEmpty
        let isSingle = picked.count == 1
        return FileItemActions(
            canDownload: access.canDownload,
            canKeepOffline: access.canDownload && isOnServer,
            canExport: access.canDownload,
            canRename: isSingle && access.canWrite && !isRoot,
            canEditText: isSingle && access.canWrite,
            canEditPermissions: isSingle && isAdmin && access.canWrite && isOnServer
                && PersonalSpace.receivedShareRoot(of: directoryPath) == nil,
            canCopy: isOnServer && !isRoot,
            canDuplicate: isOnServer && isListed && !isRoot && access.canReceive(picked),
            canMove: access.canMove && !isRoot,
            canCompress: access.canCompress && !isRoot,
            canExtract: isSingle && canExtract(first) && access.canExtract,
            extractNeedsServer: isSingle && access.canExtract && needsNewerServerToExtract(first)
                ? ServerFeatureRequirement.archives.neededVersion
                : nil,
            canShare: access.canShare && isOnServer && !isRoot,
            canDelete: access.canDelete && !isRoot
        )
    }

    private func searchHitActions(for picked: [FileItem]) -> FileItemActions {
        guard !shouldShowDeviceContent else { return FileItemActions() }
        let isInOpenFolder = !directoryPath.isEmpty && picked.allSatisfy { $0.id.hasPrefix(directoryPath + "/") }
        guard isInOpenFolder else {
            return FileItemActions(
                canDownload: true,
                canKeepOffline: true,
                canExport: true,
                canCopy: true,
                canMove: true,
                canDelete: true
            )
        }
        guard let access else { return FileItemActions() }
        return FileItemActions(
            canDownload: access.canDownload,
            canKeepOffline: access.canDownload,
            canExport: access.canDownload,
            canCopy: true,
            canMove: access.canMove,
            canDelete: access.canDelete
        )
    }
}

extension BrowseFeature.State {
    func hasMoreActions(for item: FileItem) -> Bool {
        guard !shouldShowDeviceContent else { return false }
        let actions = actions(for: item)
        return item.isDirectory || item.isHTML || isVersionsEnabled || canOpenInOfficeEditor(item)
            || actions.canEditPermissions || actions.canCopy || actions.canCompress
    }
}
