import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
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

    public var selectedCount: Int {
        selectedDownloadIDs.count + selectedPinnedPaths.count
    }

    var selectedDownloadURLs: [URL] {
        downloads.filter { selectedDownloadIDs.contains($0.id) }.map(\.url)
    }

    var inspectedRowID: String? {
        guard tableSelection.count == 1, path.isEmpty, previewHost == nil, serverURL != nil else { return nil }
        return tableSelection.first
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
