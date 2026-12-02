import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Localization
import PhotosUI
import SwiftUI

private enum BrowseViewMode: String {
    /// `table` is the Mac only sortable column view.
    case list, grid, table
}

/// The list body shown at every depth of Browse: root and every pushed subfolder render this
/// same view, scoped to their own `BrowseFeature` store. The list/grid choice is a per device
/// display preference, so it's stored here rather than in `BrowseFeature.State`.
struct BrowseContentView: View {
    @Bindable var store: StoreOf<BrowseFeature>
    /// Observed only to refresh the offline badges when a download completes.
    @AppStorage(AppStorageKeys.browseViewMode) private var viewModeRaw = BrowseViewMode.list.rawValue
    @AppStorage(AppStorageKeys.keepClipboardAfterCopy) private var shouldKeepClipboardPreference = false
    @State private var presented: Presented?
    @State private var toastMessage: DSToastMessage?
    /// The item whose "Create Share Link" sheet is open; the sheet owns its own store.
    @State private var shareTarget: FileItem?
    /// Counts finished pulls to refresh, only as a `.hapticFeedback` trigger.
    @State private var refreshCount = 0
    @State private var photosSelection: [PhotosPickerItem] = []
    /// Pairs each cell with the preview cover for the native `.zoom` open and swipe to dismiss.
    @Namespace private var previewTransition
    @State private var sourceVisibility = PreviewSourceVisibility()
    /// The image the gallery is currently showing (it swipes between siblings). Drives the
    /// cover's `.zoom` source and scrolls the matching cell into view, so dismissing after a
    /// swipe morphs back to the visible image instead of the one first tapped. `nil` until the
    /// gallery reports a page, then the tapped item's id is used.
    @State private var galleryCurrentItemID: String?
    @Environment(\.isSplitViewDetail) private var isSplitViewDetail
    @Environment(\.isRegularLayout) private var isRegularLayout
    /// The screen's bottom safe area (the home indicator), part of the path bar's clearance.
    @State private var bottomSafeInset: CGFloat = 0
    /// From the folder picker appearing until its sheet has fully closed.
    @State private var isDestinationPickerOnScreen = false
    @Shared(.inMemory(UploadBarChrome.visibilityKey)) private var isUploadBarVisible = false
    @Shared(.inMemory(UploadBarChrome.heightKey)) private var uploadBarHeight = UploadBarChrome.fallbackHeight

    /// A Mac keeps a copied item on the clipboard after pasting, as Finder does; iOS asks.
    private var shouldKeepClipboardAfterCopy: Bool {
        #if os(macOS)
            true
        #else
            shouldKeepClipboardPreference
        #endif
    }

    private var viewMode: BrowseViewMode {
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
    private var displayTitle: String {
        store.directoryPath.isEmpty ? L10n.Browse.navigationTitle : store.title
    }

    private var previewSource: BrowsePreviewSource {
        BrowsePreviewSource(namespace: previewTransition, visibility: sourceVisibility)
    }

    private func handleTap(_ item: FileItem) {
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
                        shareTarget: $shareTarget,
                        isDestinationPickerOnScreen: $isDestinationPickerOnScreen,
                        toastMessage: $toastMessage
                    )
                }
            }
            .modifier(BrowseActionSheets(
                store: store,
                isInPreview: false,
                shareTarget: $shareTarget,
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
                shareTarget: $shareTarget,
                galleryCurrentItemID: $galleryCurrentItemID
            ))
        #if os(macOS)
            .modifier(BrowsePanels(
                store: store,
                isPeeking: $presented.isPresenting(.peek),
                shareTarget: $shareTarget,
                toastMessage: $toastMessage,
                onOpen: handleTap
            ))
        #endif
    }

    @ViewBuilder
    private var loadingSkeleton: some View {
        if viewMode == .table {
            #if os(macOS)
                MacBrowseTableSkeleton()
            #endif
        } else {
            BrowseSkeletonView(isGridView: viewMode == .grid)
        }
    }

    private var browsingContent: some View {
        Group {
            if isInitialLoad {
                BrowseDelayedSkeleton { loadingSkeleton }
                    .transition(.opacity)
            } else if viewMode == .table, isTableShown {
                #if os(macOS)
                    MacBrowseContentTable(
                        store: store,
                        shouldKeepClipboard: shouldKeepClipboardAfterCopy,
                        isFilesPickerPresented: $presented.isPresenting(.filesPicker),
                        onOpen: handleTap,
                        isPeeking: $presented.isPresenting(.peek)
                    ) { fileActionsMenu(for: $0) }
                #else
                    VStack(spacing: 0) {
                        BrowsePadTable(store: store, source: previewSource, onOpen: handleTap) {
                            fileActionsMenu(for: $0)
                        }
                        BrowseOfflineFooter(store: store)
                    }
                    .transition(.opacity)
                #endif
            } else if viewMode != .grid {
                BrowseListContent(
                    store: store,
                    source: previewSource,
                    shouldKeepClipboard: shouldKeepClipboardAfterCopy,
                    bottomClearance: bottomChromeClearance,
                    scrollTargetID: galleryCurrentItemID,
                    onTap: handleTap
                ) { fileActionsMenu(for: $0) }
                    .transition(.opacity)
            } else {
                BrowseGridContent(
                    store: store,
                    source: previewSource,
                    shouldKeepClipboard: shouldKeepClipboardAfterCopy,
                    bottomClearance: bottomChromeClearance,
                    scrollTargetID: galleryCurrentItemID,
                    onTap: handleTap
                ) { fileActionsMenu(for: $0) }
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(DSMotion.contentReveal, value: isInitialLoad)
        .platformAccentTint()
        .refreshable {
            await store.send(.refreshButtonTapped).finish()
            refreshCount += 1
        }
        #if os(macOS)
        .toolbarRefresh(onRefresh: { await store.send(.refreshButtonTapped).finish() }) {
            refreshCount += 1
        }
        .focusedSceneValue(
            \.uploadToVisibleFolder,
            !store.isSelecting && store.canUploadHere
                ? UploadToVisibleFolderAction { presented = .filesPicker }
                : nil
        )
        #endif
        .focusedSceneValue(\.browseCreateAvailability, store.createAvailability)
        .hapticFeedback(.success, trigger: refreshCount) { _, _ in store.phase.errorMessage == nil }
        .hapticFeedback(.error, trigger: store.phase.errorMessage) { _, newValue in newValue != nil }
        .overlay {
            overlayStateContent
                .id(overlayState)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Scoped to the overlay so an implicit animation can't catch sibling geometry
                // settling on first appear (same fix as `SharedView`).
                .animation(DSMotion.stateFade, value: overlayState)
        }
        .animation(DSMotion.stateFade, value: store.dataSource)
        .safeAreaInset(edge: .top, spacing: 0) {
            PinnedTitleSearchHeader(
                title: displayTitle,
                selectionTitle: store.isSelecting ? L10n.Common.selectedCount(store.selectedItems.count) : nil,
                subtitle: store.headerSubtitle,
                crumbs: store.headerCrumbs,
                onCrumbTapped: { store.send(.delegate(.openPath(path: $0.path, title: $0.title))) },
                searchText: $store.searchQuery.sending(\.searchQueryChanged),
                shouldFadeIntoContent: viewMode != .table,
                isSearchPending: store.isSearchPending,
                inspector: store.inspectorToggle
            ) {
                // The Mac shows these natively, as a scope bar and search field tokens.
                #if os(iOS)
                    BrowseFilterChipRow(store: store)
                        .padding(.horizontal, isRegularLayout ? PaneInset.sectionHeader : .zero)
                        .padding(.bottom, isRegularLayout ? .space12 : .zero)
                #endif
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationHistoryTitle(displayTitle)
        #if os(iOS)
            .modifier(PadBrowseChrome(
                store: store,
                shareTarget: $shareTarget,
                uploads: uploadBindings,
                isGrid: .isGrid($viewModeRaw, grid: BrowseViewMode.grid.rawValue, list: BrowseViewMode.list.rawValue)
            ))
        #endif
            .toolbar {
                BrowseCompactToolbar(
                    store: store,
                    isGridView: viewMode == .grid,
                    isTableView: viewMode == .table,
                    showsTrash: store.shouldShowTrashButton && !isSplitViewDetail,
                    shouldKeepClipboard: shouldKeepClipboardAfterCopy,
                    uploads: uploadBindings,
                    onToggleViewMode: {
                        withAnimation(DSMotion.contentReveal) {
                            viewModeRaw = (viewMode == .grid ? BrowseViewMode.list : .grid).rawValue
                        }
                    },
                    onSort: { presented = .sort }
                )
            }
            .modifier(UploadPickers(
                isFilesPickerPresented: $presented.isPresenting(.filesPicker),
                isPhotosPickerPresented: $presented.isPresenting(.photosPicker),
                isCameraPresented: $presented.isPresenting(.camera),
                isCameraDeniedAlertPresented: $presented.isPresenting(.cameraDenied),
                photosSelection: $photosSelection,
                onDocumentsPicked: { urls in
                    guard !urls.isEmpty else { return }
                    store.send(.beginUpload(.documents(urls)))
                },
                onPhotosPicked: { items in
                    guard !items.isEmpty else { return }
                    store.send(.beginUpload(.photos(items)))
                    photosSelection = []
                },
                onCameraCaptured: { url in
                    store.send(.beginUpload(.camera(url)))
                }
            ))
        #if os(macOS)
            .modifier(MacFinderDrop(
                serverURL: store.serverURL,
                scope: store.cacheScope,
                isEnabled: store.canUploadHere && !store.isSelecting,
                onDrop: { urls in store.send(.beginUpload(.documents(urls))) },
                onDropItems: { items in
                    guard !store.directoryPath.isEmpty else { return }
                    store.send(.itemsDroppedFromOtherWindow(items, destination: store.directoryPath))
                }
            ))
        #else
            .modifier(IOSBrowseBackgroundDragDrop(store: store))
        #endif
            .selectModeChrome(isSelecting: store.isSelecting)
            .prefersToolbarItemsInVerticalBar()
            .toolbar { BrowseSelectionToolbar(store: store) { shareTarget = $0 } }
            .modifier(BrowseListSheets(store: store, isSortSheetPresented: $presented.isPresenting(.sort)))
        #if os(macOS)
            .modifier(ArchivePeekPresenter(store: store))
        #endif
    }

    private var previewPresentedBinding: Binding<Bool> {
        Binding(
            get: { store.previewItem != nil && store.isPreviewContentReady && !store.isArchivePeek },
            set: {
                if !$0 {
                    store.send(.previewDismissed)
                }
            }
        )
    }

    private var isTableShown: Bool {
        #if os(macOS)
            store.isSearching || !store.isSelecting
        #else
            !store.isSearching
        #endif
    }

    private enum Presented {
        case sort
        case peek
        case filesPicker
        case photosPicker
        case camera
        case cameraDenied
    }

    private var uploadBindings: UploadPickerBindings {
        UploadPickerBindings(
            files: $presented.isPresenting(.filesPicker),
            photos: $presented.isPresenting(.photosPicker),
            camera: $presented.isPresenting(.camera),
            cameraDenied: $presented.isPresenting(.cameraDenied)
        )
    }

    private func fileActionsMenu(for item: FileItem) -> some View {
        FileActionsMenu(
            store: store,
            item: item,
            onShare: { shareTarget = $0 },
            onOpenWithFailed: { toastMessage = .failure($0) }
        )
    }

    /// A fetch with nothing yet to show: the first load of this folder (including the frame
    /// before `onAppear` starts it) or a retry after a failed first load. Drives the loading
    /// skeleton and suppresses the empty state so a fresh folder never flashes "folder is
    /// empty" for a frame.
    private var overlayState: BrowseOverlayState {
        BrowseOverlayState(store: store)
    }

    private var overlayStateContent: some View {
        BrowseOverlayContent(
            store: store,
            skeleton: { BrowseDelayedSkeleton { loadingSkeleton } },
            emptyFolder: { emptyFolderActions }
        )
    }

    private var isInitialLoad: Bool {
        !store.isListingKnown && store.items.isEmpty && store.phase.errorMessage == nil
    }

    private var bottomChromeClearance: CGFloat {
        let showsPathBar = !store.directoryPath.isEmpty && BrowseBreadcrumbBarMetrics
            .isShown(browseViewModeRaw: viewModeRaw)
        return (showsPathBar ? BrowseBreadcrumbBarMetrics.contentClearance + bottomSafeInset : 0)
            + (isUploadBarVisible ? uploadBarHeight + UploadBarChrome.gap : 0)
    }

    private var emptyFolderActions: some View {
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
