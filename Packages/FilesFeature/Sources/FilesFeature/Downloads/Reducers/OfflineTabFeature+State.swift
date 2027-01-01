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
    var displayedDownloads: [LocalDownload] {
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
                lhs.element.sizeBytes ?? 0 < rhs.element.sizeBytes ?? 0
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
        OfflineRemovalRequest.title(names: savedFile.deleteConfirmationItem.map { [$0.fileName] } ?? [])
    }

    var bulkDeleteConfirmationTitle: String {
        OfflineRemovalRequest.title(
            names: selectedPinnedPaths.map { ($0 as NSString).lastPathComponent }
                + downloads.filter { selectedDownloadIDs.contains($0.id) }.map(\.fileName)
        )
    }

    var selectedCount: Int {
        selectedDownloadIDs.count + selectedPinnedPaths.count
    }

    func canShareSelection(_ pinned: [OfflinePinnedRootUsage]) -> Bool {
        !selectedDownloadIDs.isEmpty || !selectedPinnedFiles(pinned).isEmpty
    }

    func selectionShare(_ pinned: [OfflinePinnedRootUsage]) -> OfflineTabFeature.Action {
        .shareButtonTapped(pinnedPaths: selectedPinnedFiles(pinned), saved: selectedDownloadURLs)
    }

    private func selectedPinnedFiles(_ pinned: [OfflinePinnedRootUsage]) -> [String] {
        pinned.map(\.root).filter { !$0.isDirectory && selectedPinnedPaths.contains($0.path) }.map(\.path)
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
