import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

/// What a row or cell needs to take part in the preview's zoom morph.
struct BrowsePreviewSource {
    let namespace: Namespace.ID
    let visibility: PreviewSourceVisibility

    func matched(_ id: String) -> PreviewMatchedSource {
        PreviewMatchedSource(id: id, namespace: namespace, visibility: visibility)
    }

    /// The row whose file is still being fetched for the preview, so it shows its spinner.
    @MainActor
    func isOpening(_ id: String, in store: StoreOf<BrowseFeature>) -> Bool {
        store.previewItem?.id == id && !store.isPreviewContentReady
    }
}

extension BrowseFeature.State {
    var isSearchFailedBannerShown: Bool {
        searchFailureMessage != nil && !isEverySearchLaneEmpty
    }

    var savedCopyFailure: LoadFailure {
        listingFailure?.shouldKeepSavedCopy == true ? .serverProblem : .unreachable
    }

    var receivedShareNames: [String: String] {
        guard let shareName, let root = PersonalSpace.receivedShareRoot(of: directoryPath) else { return [:] }
        return [root: shareName]
    }

    /// Root only, outside search and select mode: the account's private folder is not a volume,
    /// so it is not something a bulk action over the listing should touch.
    var shouldShowPersonalSpace: Bool {
        directoryPath.isEmpty && isPersonalSpaceEnabled && !isSearching && !isSelecting
    }

    var isPersonalSpaceSelected: Bool {
        shouldShowPersonalSpace && selectedItemIDs == [PersonalSpace.rootPath]
    }

    var hasNothingToList: Bool {
        !hasDisplayedItems && !shouldShowPersonalSpace
    }

    var rootEmptyGuide: ListGuide? {
        guard directoryPath.isEmpty else { return nil }
        return isUserVolumesEnabled && !isAdmin ? .browseRootUnassigned : .browseRootNoVolumes
    }

    var failureGuide: ListGuide? {
        guard phase.errorMessage != nil else { return nil }
        return switch listingFailure {
        case .folderMissing: .folderMissing
        case let .serverProblem(statusCode): .serverProblem(statusCode: statusCode)
        case nil: nil
        }
    }

    var readOnlyEmptyGuide: ListGuide? {
        guard !directoryPath.isEmpty, !isSelecting, !isSearching, let access,
              !access.canWrite, !access.canUpload, !access.canCreateFolder, !access.canCreateFile
        else { return nil }
        return .readOnlyFolder(canDownload: access.canDownload)
    }

    /// The Trash button sits in the root's toolbar on iPhone and iPad; the Mac has a sidebar row instead.
    var shouldShowTrashButton: Bool {
        #if os(iOS)
            directoryPath.isEmpty && isTrashAvailable && !isSearching && !isSelecting
        #else
            false
        #endif
    }

    /// The Mac table and an inspector showing the item rename in place; search and previews use the sheet.
    var renameSurface: RenameSurface {
        #if os(macOS)
            previewItem == nil && !isSearching ? .table : .sheet
        #else
            renameSheetItem != nil && renameSheetItem?.id == infoItem?.id && previewItem == nil ? .inspector : .sheet
        #endif
    }
}

extension FileItem {
    static var personalSpaceRow: FileItem {
        FileItem(
            name: PersonalSpace.rootPath,
            path: "",
            dateModified: .distantPast,
            size: 0,
            kind: FileItem.directoryKind
        )
    }
}

enum RenameSurface {
    case sheet
    case table
    case inspector
}
