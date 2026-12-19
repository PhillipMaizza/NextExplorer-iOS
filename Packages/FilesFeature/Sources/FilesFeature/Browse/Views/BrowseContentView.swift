import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesPermissions
import FilesPreview
import FilesSettings
import FilesSupport
import FilesTransfers
import FolderPickerFeature
import Localization
import NXTSwiftUI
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
    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) var shouldShowExtensionWhenRenaming = false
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
        store.send(.rowButtonTapped(item))
    }

    var body: some View {
        browsingContent
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomSafeInset = $0 }
            .dsSheet(item: $store.scope(state: \.uploads.uploadReview, action: \.uploads.uploadReview)) { reviewStore in
                UploadReviewView(store: reviewStore, preview: PickedFilePreview.init) { file, onConfirm, onCancel in
                    NameInputSheet(
                        icon: IconKit.rename,
                        title: L10n.Browse.renameTitle,
                        label: L10n.Browse.renameLabel,
                        placeholder: L10n.Browse.renameNamePlaceholder,
                        confirmTitle: L10n.Common.save,
                        initialName: displayFileName(
                            file.fileName,
                            isDirectory: false,
                            showExtension: shouldShowExtensionWhenRenaming
                        ),
                        isBusy: false,
                        additionalRule: { [files = reviewStore.files] name in
                            FileNameValidation.takenMessage(
                                name,
                                in: files.map(\.pickerItem),
                                except: file.pickerItem.id
                            )
                        },
                        onConfirm: {
                            onConfirm(renamedFileName(
                                typed: $0,
                                hiddenExtension: hiddenFileExtension(
                                    file.fileName,
                                    isDirectory: false,
                                    showExtension: shouldShowExtensionWhenRenaming
                                )
                            ))
                        },
                        onCancel: onCancel
                    )
                }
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
                        isDestinationPickerOnScreen: $isDestinationPickerOnScreen
                    )
                }
            }
            .modifier(BrowseActionSheets(
                store: store,
                isInPreview: false,
                shareTarget: shareTarget,
                isDestinationPickerOnScreen: $isDestinationPickerOnScreen
            ))
            .modifier(LaunchFolderAlerts(store: store, isFrontmost: store.previewItem == nil))
            .modifier(BrowseToasts(
                store: store,
                isInPreview: false,
                extraBottomInset: bottomChromeClearance
            ))
            .modifier(BrowseScreenLifecycle(
                store: store,
                sourceVisibility: sourceVisibility,
                shareTarget: shareTarget,
                galleryCurrentItemID: $galleryCurrentItemID
            ))
        #if os(macOS)
            .modifier(BrowsePanels(
                store: store,
                isPeeking: presentation.isPresenting(.peek),
                shareTarget: shareTarget,
                onOpen: handleTap
            ))
        #endif
    }

    @ViewBuilder
    var loadingSkeleton: some View {
        if viewMode == .table, store.isSearching {
            ColumnsTableSkeleton(columns: SkeletonColumn.search)
        } else if viewMode == .table {
            ColumnsTableSkeleton(columns: SkeletonColumn.browse)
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

    var presentation: Binding<BrowsePresentation?> {
        $store.presented.sending(\.presentedChanged)
    }

    var uploadPicker: Binding<UploadPicker?> {
        Binding(
            get: {
                if case let .upload(picker) = store.presented {
                    picker
                } else {
                    nil
                }
            },
            set: { picker in
                if let picker {
                    store.send(.presentedChanged(.upload(picker)))
                } else if case .upload = store.presented {
                    store.send(.presentedChanged(nil))
                }
            }
        )
    }

    func fileActionsMenu(for item: FileItem) -> some View {
        FileActionsMenu(
            store: store,
            item: item,
            onShare: { store.send(.shareTargetChanged($0)) },
            onOpenWithFailed: { store.send(.toastRaised(.failure($0))) }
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
            picker: uploadPicker
        )
    }
}
