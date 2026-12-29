import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import FilesTransfers
import Localization
import NXTSwiftUI
import PhotosUI
import SwiftUI

extension BrowseContentView {
    private var headerSubtitle: String? {
        #if os(macOS)
            store.headerSubtitle
        #else
            isRegularLayout ? nil : store.headerSubtitle
        #endif
    }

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
                        isFilesPickerPresented: presentation.isPresenting(.upload(.files)),
                        onOpen: handleTap,
                        isPeeking: presentation.isPresenting(.peek)
                    ) { fileActionsMenu(for: $0) }
                #else
                    VStack(spacing: 0) {
                        if store.isSearching {
                            BrowseSearchPadTable(
                                lanes: store.shownSearchLanes,
                                results: store.searchResultSections,
                                isFailureBannerShown: store.searchFailureMessage != nil,
                                isInspectorOpen: store.isInspectorOpen,
                                selectedIDs: store.isSelecting ? store.selectedItemIDs : nil,
                                inspectedID: store.inspectedSearchResult?.id,
                                favoritePaths: store.favoritePaths,
                                serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil,
                                shareNames: store.receivedShareNames,
                                onSelect: { store.send(.itemSelectionToggled($0.id)) },
                                onOpen: { store.send(.searchResultButtonTapped($0)) },
                                onInspect: { store.send(.searchResultInspected($0)) },
                                onShowInFolder: { store.send(.searchResultEnclosingFolderButtonTapped($0)) },
                                launchFolder: { result in
                                    LaunchFolderOption(
                                        isLaunchFolder: store.launchFolder == result.id,
                                        onToggle: { store.send(.launchFolderToggled(result.actionItem)) }
                                    )
                                }
                            ) {
                                if BrowseSearchFooter.isShown(store, isRegular: true) {
                                    BrowseSearchFooter(store: store, isRegular: true)
                                }
                            }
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
                #if os(iOS)
                    .modifier(PadItemCommands(store: store, onOpen: handleTap))
                #endif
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
                ? UploadToVisibleFolderAction { store.send(.presentedChanged(.upload(.files))) }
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
                selectionTitle: store.isSelecting ? SelectionTitle.text(count: store.selectedItems.count) : nil,
                subtitle: headerSubtitle,
                crumbs: store.headerCrumbs,
                onCrumbTapped: { store.send(.delegate(.openPath(path: $0.path, title: $0.title))) },
                searchText: $store.searchQuery.sending(\.search.searchQueryChanged),
                shouldShowSearchField: isRegularLayout
                    ? store.isListingKnown || store.phase.errorMessage == nil
                    : store.hasSomethingToSearch,
                shouldFadeIntoContent: viewMode != .table,
                isSearchPending: store.isSearchPending,
                inspector: store.inspectorToggle,
                titleBadges: titleBadges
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
                uploads: uploadPicker,
                isGrid: viewModeRaw == FileListViewMode.grid.rawValue
            ))
            .transferRingToolbar()
            .toolbar {
                BrowseCompactToolbar(
                    store: store,
                    viewMode: viewMode,
                    showsTrash: store.shouldShowTrashButton && !isSplitViewDetail,
                    shouldKeepClipboard: shouldKeepClipboardAfterCopy,
                    uploads: uploadPicker,
                    onToggleViewMode: {
                        withAnimation(DSMotion.contentReveal) {
                            viewModeRaw = (viewMode == .grid ? FileListViewMode.list : .grid).rawValue
                        }
                    },
                    onSort: { store.send(.presentedChanged(.sort)) }
                )
            }
        #endif
            .modifier(UploadPickers(
                picker: uploadPicker,
                photosSelection: $photosSelection,
                onDocumentsPicked: { urls in
                    guard !urls.isEmpty else { return }
                    store.send(.uploads(.uploadSourcePicked(.documents(urls))))
                },
                onPhotosPicked: { items in
                    guard !items.isEmpty else { return }
                    store.send(.uploads(.uploadSourcePicked(.photos(items))))
                    photosSelection = []
                },
                onCameraCaptured: { url in
                    store.send(.uploads(.uploadSourcePicked(.camera(url))))
                }
            ))
        #if os(macOS)
            .modifier(MacFinderDrop(
                serverURL: store.serverURL,
                scope: store.cacheScope,
                isEnabled: store.canUploadHere && !store.isSelecting,
                onDrop: { urls in store.send(.uploads(.filesDropped(urls))) },
                onDropItems: { items in
                    guard !store.directoryPath.isEmpty else { return }
                    store.send(.itemsDroppedFromOtherWindow(items, destination: store.directoryPath))
                }
            ))
        #else
            .modifier(IOSBrowseBackgroundDragDrop(store: store))
            .safeAreaInset(edge: .bottom, spacing: .zero) { pasteBar }
            .animation(DSMotion.stateFade, value: store.stagedClipboard)
            .selectionPanel(store.selectionPanelActions { store.send(.shareTargetChanged($0)) })
        #endif
            .selectModeChrome(isSelecting: store.isSelecting)
            .prefersToolbarItemsInVerticalBar()
            .modifier(BrowseListSheets(
                store: store,
                isSortSheetPresented: presentation.isPresenting(.sort),
                isReadOnlyInfoPresented: presentation.isPresenting(.readOnlyInfo)
            ))
        #if os(macOS)
            .modifier(ArchivePeekPresenter(store: store))
        #endif
    }

    private var titleBadges: [TitleBadge] {
        var badges: [TitleBadge] = []
        if store.isLaunchFolderOpen {
            badges.append(TitleBadge(
                icon: IconKit.homeFill,
                label: L10n.Browse.launchFolderInfoTitle,
                onTap: { store.send(.launchFolderBadgeTapped) }
            ))
        }
        if store.readOnlyEmptyGuide != nil {
            badges.append(TitleBadge(
                icon: IconKit.lock,
                label: L10n.EmptyGuide.readOnlyTitle,
                tint: .secondaryDS,
                onTap: { store.send(.presentedChanged(.readOnlyInfo)) }
            ))
        }
        return badges
    }

    #if os(iOS)
        @ViewBuilder
        private var pasteBar: some View {
            if !isRegularLayout, let staged = store.stagedClipboard {
                BrowsePasteBar(
                    staged: staged,
                    onPaste: {
                        store.send(
                            .pasteButtonTapped(keepItemsAfterCopy: shouldKeepClipboardAfterCopy),
                            animation: DSMotion.listDiff
                        )
                    },
                    onClear: { store.send(.clipboardCleared, animation: DSMotion.listDiff) }
                )
                .transition(.dsSlide(from: .bottom))
            }
        }
    #endif
}
