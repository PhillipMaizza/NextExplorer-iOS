import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Localization
import PhotosUI
import SwiftUI

enum BrowseViewMode: String {
    /// `table` is the Mac only sortable column view.
    case list, grid, table
}

/// The list body shown at every depth of Browse: root and every pushed subfolder render this
/// same view, scoped to their own `BrowseFeature` store. The list/grid choice is a per device
/// display preference, so it's stored here rather than in `BrowseFeature.State`.
struct BrowseContentView: View {
    @Bindable var store: StoreOf<BrowseFeature>
    /// Observed only to refresh the offline badges when a download completes.
    @AppStorage(AppStorageKeys.browseViewMode) var viewModeRaw = BrowseViewMode.list.rawValue
    @AppStorage(AppStorageKeys.keepClipboardAfterCopy) var shouldKeepClipboardPreference = false
    @State var presented: Presented?
    @State var toastMessage: DSToastMessage?
    /// Counts finished pulls to refresh, only as a `.hapticFeedback` trigger.
    @State var refreshCount = 0
    @State var photosSelection: [PhotosPickerItem] = []
    /// Pairs each cell with the preview cover for the native `.zoom` open and swipe to dismiss.
    @Namespace var previewTransition
    @State var sourceVisibility = PreviewSourceVisibility()
    /// The image the gallery is currently showing (it swipes between siblings). Drives the
    /// cover's `.zoom` source and scrolls the matching cell into view, so dismissing after a
    /// swipe morphs back to the visible image instead of the one first tapped. `nil` until the
    /// gallery reports a page, then the tapped item's id is used.
    @State var galleryCurrentItemID: String?
    @Environment(\.isSplitViewDetail) var isSplitViewDetail
    @Environment(\.isRegularLayout) var isRegularLayout
    /// The screen's bottom safe area (the home indicator), part of the path bar's clearance.
    @State var bottomSafeInset: CGFloat = 0
    /// From the folder picker appearing until its sheet has fully closed.
    @State var isDestinationPickerOnScreen = false
    @Shared(.inMemory(UploadBarChrome.visibilityKey)) var isUploadBarVisible = false
    @Shared(.inMemory(UploadBarChrome.heightKey)) var uploadBarHeight = UploadBarChrome.fallbackHeight

    var shareTarget: Binding<FileItem?> {
        $store.shareTarget.sending(\.shareTargetChanged)
    }

    /// A Mac keeps a copied item on the clipboard after pasting, as Finder does; iOS asks.
    var shouldKeepClipboardAfterCopy: Bool {
        #if os(macOS)
            true
        #else
            shouldKeepClipboardPreference
        #endif
    }

    var viewMode: BrowseViewMode {
        #if os(macOS)
            return .table
        #else
            let mode = BrowseViewMode(rawValue: viewModeRaw) ?? .list
            guard !isRegularLayout else { return mode == .grid ? .grid : .table }
            return mode == .table ? .list : mode
        #endif
    }

    /// The root's title is rederived from `L10n` here rather than read from `store.title` (which
    /// captured it once at login) so it relocalizes live when the language changes. Pushed
    /// subfolders show their real folder name from `store.title`.
    var displayTitle: String {
        store.directoryPath.isEmpty ? L10n.Browse.navigationTitle : store.title
    }

    var previewSource: BrowsePreviewSource {
        BrowsePreviewSource(namespace: previewTransition, visibility: sourceVisibility)
    }

    func handleTap(_ item: FileItem) {
        // A second tap while the row spinner is up cancels the in flight open (a slow fetch
        // has no other way out: the cover isn't presented yet).
        if previewSource.isOpening(item.id, in: store) {
            store.send(.previewDismissed)
            return
        }
        store.send(.rowTapped(item))
    }

    var body: some View {
        browsingContent
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomSafeInset = $0 }
            .dsSheet(item: $store.scope(state: \.uploadReview, action: \.uploadReview)) { reviewStore in
                UploadReviewView(store: reviewStore)
            }
            .dsSheet(item: $store.scope(state: \.permissions, action: \.permissions)) { permissionsStore in
                PermissionsSheet(store: permissionsStore)
            }
            .fullScreenCover(isPresented: previewPresentedBinding) {
                // `isPresented`, not `item:`; so an in place rename (which changes the item's
                // id) updates the cover's content instead of dismissing and re presenting it.
                if let item = store.previewItem {
                    BrowsePreviewCover(
                        store: store,
                        item: item,
                        zoomContext: PreviewZoomContext(namespace: previewTransition, visibility: sourceVisibility),
                        galleryCurrentItemID: $galleryCurrentItemID,
                        shareTarget: shareTarget,
                        isDestinationPickerOnScreen: $isDestinationPickerOnScreen,
                        toastMessage: $toastMessage
                    )
                }
            }
            .modifier(BrowseActionSheets(
                store: store,
                isInPreview: false,
                shareTarget: shareTarget,
                isDestinationPickerOnScreen: $isDestinationPickerOnScreen
            ))
            .modifier(BrowseToasts(
                store: store,
                toastMessage: $toastMessage,
                isInPreview: false,
                extraBottomInset: bottomChromeClearance
            ))
            .modifier(BrowseToastEvents(store: store, toastMessage: $toastMessage))
            .modifier(BrowseScreenLifecycle(
                store: store,
                sourceVisibility: sourceVisibility,
                shareTarget: shareTarget,
                galleryCurrentItemID: $galleryCurrentItemID
            ))
        #if os(macOS)
            .modifier(BrowsePanels(
                store: store,
                isPeeking: $presented.isPresenting(.peek),
                shareTarget: shareTarget,
                toastMessage: $toastMessage,
                onOpen: handleTap
            ))
        #endif
    }

    @ViewBuilder
    var loadingSkeleton: some View {
        if viewMode == .table {
            #if os(macOS)
                MacBrowseTableSkeleton()
            #endif
        } else {
            BrowseSkeletonView(isGridView: viewMode == .grid)
        }
    }

    var previewPresentedBinding: Binding<Bool> {
        Binding(
            get: { store.previewItem != nil && store.isPreviewContentReady && !store.isArchivePeek },
            set: {
                if !$0 {
                    store.send(.previewDismissed)
                }
            }
        )
    }

    var isTableShown: Bool {
        #if os(macOS)
            store.isSearching || !store.isSelecting
        #else
            true
        #endif
    }

    enum Presented {
        case sort
        case peek
        case filesPicker
        case photosPicker
        case camera
        case cameraDenied
    }

    var uploadBindings: UploadPickerBindings {
        UploadPickerBindings(
            files: $presented.isPresenting(.filesPicker),
            photos: $presented.isPresenting(.photosPicker),
            camera: $presented.isPresenting(.camera),
            cameraDenied: $presented.isPresenting(.cameraDenied)
        )
    }

    func fileActionsMenu(for item: FileItem) -> some View {
        FileActionsMenu(
            store: store,
            item: item,
            onShare: { store.send(.shareTargetChanged($0)) },
            onOpenWithFailed: { toastMessage = .failure($0) }
        )
    }

    /// A fetch with nothing yet to show: the first load of this folder (including the frame
    /// before `onAppear` starts it) or a retry after a failed first load. Drives the loading
    /// skeleton and suppresses the empty state so a fresh folder never flashes "folder is
    /// empty" for a frame.
    var overlayState: BrowseOverlayState {
        BrowseOverlayState(store: store)
    }

    var overlayStateContent: some View {
        BrowseOverlayContent(
            store: store,
            skeleton: { BrowseDelayedSkeleton { loadingSkeleton } },
            emptyFolder: { emptyFolderActions }
        )
    }

    var isInitialLoad: Bool {
        !store.isListingKnown && store.items.isEmpty && store.phase.errorMessage == nil
    }

    var bottomChromeClearance: CGFloat {
        let showsPathBar = !store.directoryPath.isEmpty && BrowseBreadcrumbBarMetrics
            .isShown(browseViewModeRaw: viewModeRaw)
        return (showsPathBar ? BrowseBreadcrumbBarMetrics.contentClearance + bottomSafeInset : 0)
            + (isUploadBarVisible ? uploadBarHeight + UploadBarChrome.gap : 0)
    }

    var emptyFolderActions: some View {
        BrowseEmptyFolderActions(
            store: store,
            title: displayTitle,
            shouldKeepClipboard: shouldKeepClipboardAfterCopy,
            isFilesPickerPresented: $presented.isPresenting(.filesPicker),
            isPhotosPickerPresented: $presented.isPresenting(.photosPicker),
            isCameraPresented: $presented.isPresenting(.camera),
            isCameraDeniedAlertPresented: $presented.isPresenting(.cameraDenied)
        )
    }
}
