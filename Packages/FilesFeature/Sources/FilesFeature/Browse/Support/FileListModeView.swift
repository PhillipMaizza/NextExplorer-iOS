import CoreModels
import DesignSystem
import SwiftUI

@MainActor
protocol FileListModeView: View {
    var viewModeRaw: String { get }
    var isRegularLayout: Bool { get }
    var previewTransition: Namespace.ID { get }
    var sourceVisibility: PreviewSourceVisibility { get }
}

extension FileListModeView {
    var zoom: PreviewZoomContext {
        PreviewZoomContext(namespace: previewTransition, visibility: sourceVisibility)
    }

    var viewMode: FileListViewMode {
        #if os(macOS)
            .list
        #else
            FileListViewMode(rawValue: viewModeRaw) ?? .list
        #endif
    }

    var isTable: Bool {
        isRegularLayout && viewMode != .grid
    }

    var isPadTable: Bool {
        #if os(iOS)
            isRegularLayout
        #else
            false
        #endif
    }
}

struct FileListModeContent<Table: View, ListBody: View, Grid: View>: View {
    let isTable: Bool
    let isLoading: Bool
    let viewMode: FileListViewMode
    @ViewBuilder let table: Table
    @ViewBuilder let list: ListBody
    @ViewBuilder let grid: Grid

    var body: some View {
        if isTable {
            if isLoading {
                #if os(macOS)
                    BrowseDelayedSkeleton { MacBrowseTableSkeleton() }
                #else
                    DSSpinner()
                #endif
            } else {
                table
                    .backgroundGradient()
                    .transition(.opacity)
            }
        } else if viewMode == .list {
            list
        } else {
            grid
        }
    }
}

#Preview {
    FileListModeContent(
        isTable: false,
        isLoading: false,
        viewMode: .list,
        table: { Text(verbatim: "Table") },
        list: { Text(verbatim: "List") },
        grid: { Text(verbatim: "Grid") }
    )
}
