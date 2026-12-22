import ComposableArchitecture
import CoreModels
import FilesClient
import FilesPreview
import SampleData
import SwiftUI

/// Distinct identities for "still loading" vs. "have a result", so swapping between the
/// two (once the fetch resolves) is a genuinely fresh sheet presentation rather than an
/// in place content change: see `FileInfoLoadingSheet`'s doc comment for why that
/// matters for getting the right height.
enum BrowseInfoSheetPhase: Identifiable, Equatable {
    case loading(FileItem)
    case result(FileItem)

    var id: String {
        switch self {
        case let .loading(item): "loading-\(item.id)"
        case let .result(item): "result-\(item.id)"
        }
    }
}

struct BrowseInfoSheetContent: View {
    let phase: BrowseInfoSheetPhase
    let metadata: FileMetadata?
    let usage: StorageUsage?
    let errorMessage: String?
    let isVersionsEnabled: Bool
    let serverURL: URL
    let account: String
    let versions: StoreOf<VersionsFeature>
    let onRetry: () -> Void
    let onDismiss: () -> Void
    let onShowAllVersions: (FileItem) -> Void

    var body: some View {
        switch phase {
        case let .loading(item):
            FileInfoLoadingSheet(item: item, serverURL: serverURL, onDismiss: onDismiss)
        case let .result(item):
            FileInfoSheet(
                item: item,
                metadata: metadata,
                usage: usage,
                errorMessage: errorMessage,
                serverURL: serverURL,
                onRetry: onRetry,
                onDismiss: onDismiss
            ) {
                #if os(iOS)
                    if isVersionsEnabled, !item.isDirectory, errorMessage == nil {
                        VersionsInfoSection(
                            item: item,
                            serverURL: serverURL,
                            account: account,
                            store: versions,
                            onShowAll: { onShowAllVersions(item) }
                        )
                    }
                #endif
            }
        }
    }
}

#Preview("Info loading") {
    BrowseInfoSheetContent(
        phase: .loading(browsePreviewItems[0]),
        metadata: nil,
        usage: nil,
        errorMessage: nil,
        isVersionsEnabled: false,
        serverURL: SampleServer.cloudURL,
        account: "",
        versions: Store(initialState: VersionsFeature.State()) { VersionsFeature() },
        onRetry: {},
        onDismiss: {},
        onShowAllVersions: { _ in }
    )
}
