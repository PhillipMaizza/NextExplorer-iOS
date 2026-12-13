import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import Localization
import SwiftUI

extension OfflineTabFeature.State {
    public var displayedDownloads: [LocalDownload] {
        let matches = searchQuery.isEmpty
            ? Array(downloads)
            : downloads.filter { SearchMatch.matches(query: searchQuery, in: $0.fileName) }
        let sorted = matches.sorted { lhs, rhs in
            switch sortOption {
            case .name:
                lhs.fileName.localizedCaseInsensitiveCompare(rhs.fileName) == .orderedAscending
            case .size:
                lhs.size < rhs.size
            case .dateAdded:
                lhs.modifiedDate < rhs.modifiedDate
            }
        }
        return sortDirection == .ascending ? sorted : sorted.reversed()
    }

    func displayedPinned(
        from usages: IdentifiedArrayOf<OfflinePinnedRootUsage>,
        isDirectory: Bool? = nil
    ) -> [OfflinePinnedRootUsage] {
        let matches = usages.enumerated().filter {
            searchQuery.isEmpty || SearchMatch.matches(query: searchQuery, in: $0.element.displayName)
        }
        let sorted = matches.sorted { lhs, rhs in
            switch sortOption {
            case .name:
                lhs.element.displayName.localizedCaseInsensitiveCompare(rhs.element.displayName) == .orderedAscending
            case .size:
                lhs.element.sizeBytes < rhs.element.sizeBytes
            case .dateAdded:
                lhs.offset < rhs.offset
            }
        }
        let ordered = (sortDirection == .ascending ? sorted : sorted.reversed()).map(\.element)
        guard let isDirectory else { return ordered }
        return ordered.filter { $0.root.isDirectory == isDirectory }
    }

    var tableSortOrder: [KeyPathComparator<OfflineTableRow>] {
        let order = sortDirection.sortOrder
        return switch sortOption {
        case .name: [KeyPathComparator(\.sortName, order: order)]
        case .size: [KeyPathComparator(\.sortSize, order: order)]
        case .dateAdded: []
        }
    }

    func selectedPinnedPaths(among shownPaths: [String]) -> [String] {
        shownPaths.filter(selectedPinnedPaths.contains)
    }

    func isSelected(_ row: OfflineTableRow) -> Bool {
        switch row {
        case let .pinned(usage): selectedPinnedPaths.contains(usage.root.path)
        case let .saved(download): selectedDownloadIDs.contains(download.id)
        }
    }

    func selectedRowIDs(in rows: [OfflineTableRow]) -> Set<String>? {
        isSelecting ? Set(rows.filter(isSelected).map(\.id)) : nil
    }

    var deleteConfirmationTitle: String {
        guard let item = savedFile.deleteConfirmationItem else { return L10n.Downloads.deleteConfirmTitle }
        return L10n.Downloads.deleteConfirmOne(item.fileName)
    }

    var bulkDeleteConfirmationTitle: String {
        if selectedDownloadIDs.count == 1, let id = selectedDownloadIDs.first, let download = downloads[id: id] {
            return L10n.Downloads.deleteConfirmOne(download.fileName)
        }
        return L10n.Downloads.deleteConfirmMany(selectedDownloadIDs.count)
    }

    public var selectedCount: Int {
        selectedDownloadIDs.count + selectedPinnedPaths.count
    }

    var selectedDownloadURLs: [URL] {
        downloads.filter { selectedDownloadIDs.contains($0.id) }.map(\.url)
    }

    var inspectedRowID: String? {
        guard tableSelection.count == 1, stack.path.isEmpty, previewCover.host == nil,
              serverURL != nil else { return nil }
        return tableSelection.first
    }

    var inspectedLocalFileURL: URL? {
        guard let inspectedLocalFile, inspectedLocalFile.rowID == inspectedRowID else { return nil }
        return inspectedLocalFile.url
    }

    func isAllSelected(pinnedCount: Int) -> Bool {
        selectedCount > 0 && selectedDownloadIDs.count == displayedDownloads.count
            && selectedPinnedPaths.count == pinnedCount
    }

    mutating func clearSelection() {
        selectedDownloadIDs = []
        selectedPinnedPaths = []
    }
}

extension OfflineTabFeature {
    struct InspectedLocalFile: Equatable {
        let rowID: String
        let url: URL?
    }
}
