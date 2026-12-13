import FilesSupport
import SwiftUI

/// What a slide across the Offline tab knows each item by: pinned items and saved files share one
/// sweep, so their ids are kept apart.
public enum OfflineTabSweepID {
    private static let pinnedPrefix = "pinned:"
    private static let downloadPrefix = "saved:"

    public static func pinned(_ path: String) -> String {
        pinnedPrefix + path
    }

    public static func download(_ id: LocalDownload.ID) -> String {
        downloadPrefix + id
    }

    static func split(_ ids: Set<String>) -> (pinnedPaths: Set<String>, downloadIDs: Set<LocalDownload.ID>) {
        (
            Set(ids.compactMap { $0.hasPrefix(pinnedPrefix) ? String($0.dropFirst(pinnedPrefix.count)) : nil }),
            Set(ids.compactMap { $0.hasPrefix(downloadPrefix) ? String($0.dropFirst(downloadPrefix.count)) : nil })
        )
    }
}

public struct OfflineTabDragToSelect: ViewModifier {
    let isSelecting: Bool
    let selectedPinnedPaths: Set<String>
    let selectedDownloadIDs: Set<LocalDownload.ID>
    let pinnedPaths: [String]
    let displayedDownloadIDs: () -> [LocalDownload.ID]
    let onSweep: (_ pinnedPaths: Set<String>, _ downloadIDs: Set<LocalDownload.ID>) -> Void

    public init(
        isSelecting: Bool,
        selectedPinnedPaths: Set<String>,
        selectedDownloadIDs: Set<LocalDownload.ID>,
        pinnedPaths: [String],
        displayedDownloadIDs: @escaping () -> [LocalDownload.ID],
        onSweep: @escaping (_ pinnedPaths: Set<String>, _ downloadIDs: Set<LocalDownload.ID>) -> Void
    ) {
        self.isSelecting = isSelecting
        self.selectedPinnedPaths = selectedPinnedPaths
        self.selectedDownloadIDs = selectedDownloadIDs
        self.pinnedPaths = pinnedPaths
        self.displayedDownloadIDs = displayedDownloadIDs
        self.onSweep = onSweep
    }

    private var selection: Set<String> {
        Set(selectedPinnedPaths.map(OfflineTabSweepID.pinned))
            .union(selectedDownloadIDs.map(OfflineTabSweepID.download))
    }

    public func body(content: Content) -> some View {
        content.dragToSelect(
            isEnabled: isSelecting,
            selection: selection,
            order: { [pinnedPaths] in
                pinnedPaths.map(OfflineTabSweepID.pinned) + displayedDownloadIDs().map(OfflineTabSweepID.download)
            },
            onChange: { ids in
                let split = OfflineTabSweepID.split(ids)
                onSweep(split.pinnedPaths, split.downloadIDs)
            }
        )
    }
}
