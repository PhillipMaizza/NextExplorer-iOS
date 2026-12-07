import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Localization
import PhotosUI
import SwiftUI

extension BrowseContentView {
    var browsingContent: some View {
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
                        if store.isSearching {
                            BrowseSearchPadTable(store: store)
                        } else {
                            BrowsePadTable(store: store, source: previewSource, onOpen: handleTap) {
                                fileActionsMenu(for: $0)
                            }
                        }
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
                BrowseSearchHeaderExtras(store: store)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationHistoryTitle(displayTitle)
        #if os(iOS)
            .modifier(PadBrowseChrome(
                store: store,
                shareTarget: shareTarget,
                uploads: uploadBindings,
                isGrid: .isGrid($viewModeRaw, grid: BrowseViewMode.grid.rawValue, list: BrowseViewMode.list.rawValue)
            ))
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
        #endif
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
            .toolbar { BrowseSelectionToolbar(store: store) { store.send(.shareTargetChanged($0)) } }
            .modifier(BrowseListSheets(store: store, isSortSheetPresented: $presented.isPresenting(.sort)))
        #if os(macOS)
            .modifier(ArchivePeekPresenter(store: store))
        #endif
    }
}
