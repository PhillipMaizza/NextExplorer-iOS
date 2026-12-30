import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

/// The trash on iPhone and iPad, pushed from the Browse root's Trash row: the Browse rows,
/// selection and sort, with how long items stay behind the toolbar's info button.
public struct TrashView: View {
    @Bindable var store: StoreOf<TrashFeature>
    @State private var isSortSheetPresented = false

    public init(store: StoreOf<TrashFeature>) {
        self.store = store
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .backgroundGradient(bottomEdge: .faded)
            .safeAreaInset(edge: .top, spacing: 0) {
                PinnedTitleSearchHeader(
                    title: L10n.Trash.title,
                    selectionTitle: store.isSelecting ? SelectionTitle.text(count: store.selectedIDs.count) : nil,
                    searchText: $store.searchQuery.sending(\.searchQueryChanged),
                    shouldShowSearchField: !store.items.isEmpty || store.phase == .loading || store.phase == .idle
                )
            }
            .navigationHistoryTitle(L10n.Trash.title)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
            .toolbar {
                TrashToolbar(store: store, onSort: { isSortSheetPresented = true })
            }
            // Below the toolbar, so its Cancel can hide the circles before select mode ends.
            .selectModeChrome(isSelecting: store.isSelecting)
            .task { store.send(.task) }
            .modifier(TrashRestorePrompts(
                store: store.scope(state: \.restore, action: \.restore),
                screenNotice: store.notice,
                refreshFailure: store.refreshFailure
            ))
        #if os(iOS)
            .selectionPanel(selectionPanelActions)
        #endif
            .dsAlert(isPresented: confirmationBinding) { confirmationAlert }
            .dsSheet(isPresented: $isSortSheetPresented) { sortSheet }
            .sheet(isPresented: textBinding) {
                TrashTextSheet(
                    state: store.text,
                    subtitle: store.openedItem
                        .map { TrashRowText.inTrash($0, now: store.now, calendar: store.calendar) },
                    onRestore: { store.send(.openedItemActionTapped(.restore)) },
                    onDeletePermanently: { store.send(.openedItemActionTapped(.deletePermanently)) },
                    onClose: { store.send(.textDismissed) }
                )
            }
        #if os(iOS)
            .dsSheet(isPresented: .shown(store.details != nil, onDismiss: { store.send(.detailsDismissed) })) {
                if let item = store.details {
                    TrashItemSheet(
                        item: item,
                        now: store.now,
                        calendar: store.calendar,
                        onAction: { store.send(.openedItemActionTapped($0)) },
                        onClose: { store.send(.detailsDismissed) }
                    )
                }
            }
        #endif
            .navigationDestination(item: $store.scope(state: \.folder, action: \.folder)) { folderStore in
                TrashFolderView(store: folderStore)
            }
    }

    #if os(iOS)
        private var selectionPanelActions: [DSPanelAction] {
            guard store.isSelecting, !store.selectedIDs.isEmpty else { return [] }
            return TrashSelectionPanel.actions(
                isEnabled: !store.isBusy,
                canRestore: store.selectedItems.contains(where: \.isAvailable),
                onRestore: { store.send(.restoreButtonTapped(store.selectedItems)) },
                onRestoreTo: { store.send(.restoreToButtonTapped(store.selectedItems)) },
                onDelete: { store.send(.deletePermanentlyButtonTapped(store.selectedItems)) }
            )
        }
    #endif

    private var content: some View {
        TrashPhaseContent(
            phase: store.phase,
            isEmpty: store.items.isEmpty,
            searchMiss: store.searchMiss,
            skeleton: .trashedItems,
            failureDetails: store.failureDetails,
            onFailureDetailsTapped: { store.send(.failureDetailsButtonTapped) },
            onClearSearch: { store.send(.searchQueryChanged("")) },
            onRetry: { store.send(.retryButtonTapped) }
        ) {
            VStack(spacing: .space12) {
                #if os(iOS)
                    if store.isEnabled {
                        ListGuideView(guide: .trash(retentionDays: store.retentionDays))
                    } else {
                        EmptyGuide(title: L10n.Trash.offTitle) {
                            EmptyGuideTile(icon: IconKit.delete)
                        } detail: {
                            GuideBody(L10n.Trash.offBody)
                        }
                    }
                #elseif os(macOS)
                    MacListGuideView(guide: .trash(retentionDays: store.retentionDays))
                        .padding(.space16)
                    footer
                        .padding(.horizontal, .space16)
                #endif
            }
            #if os(iOS)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            #else
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            #endif
        } loaded: {
            list
                .dragToSelect(
                    isEnabled: store.isSelecting,
                    selection: store.selectedIDs,
                    order: { store.displayedItems.map(\.id) },
                    onChange: { store.send(.selectionSwept($0)) }
                )
                .refreshable { await store.send(.refreshPulled).finish() }
        }
    }

    private var list: some View {
        let items = store.displayedItems
        let firstID = items.first?.id
        let lastID = items.last?.id
        return DSGroupedList {
            Section {
                ForEach(items) { item in
                    row(item, isFirst: item.id == firstID, isLast: item.id == lastID)
                }
            } footer: {
                footer
                    .textCase(nil)
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, .space4, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .animation(DSMotion.listDiff, value: items)
    }

    /// That the trash is off, under the list: deletes no longer come here. How long items stay is
    /// behind the toolbar's info button.
    @ViewBuilder
    private var footer: some View {
        if !store.isEnabled {
            DSNote(L10n.Trash.disabledNotice, kind: .warning)
        }
    }

    private func row(_ item: TrashItem, isFirst: Bool, isLast: Bool) -> some View {
        SelectableListRow(
            selectionID: item.id,
            isSelecting: store.isSelecting,
            isSelected: store.selectedIDs.contains(item.id),
            isFirst: isFirst,
            isLast: isLast,
            onTap: { store.send(store.state.opensDetails(item) ? .detailsButtonTapped(item) : .itemButtonTapped(item)) }
        ) {
            FileRowView(
                name: item.name,
                isDirectory: item.isDirectory,
                subtitle: TrashRowText.subtitle(
                    item,
                    sortedBy: store.sortOption,
                    now: store.now,
                    calendar: store.calendar
                ),
                subtitleWarning: TrashRowText.warning(item, now: store.now, calendar: store.calendar),
                mark: TrashRowText.mark(item),
                kind: TrashRowText.kind(item.name, isDirectory: item.isDirectory),
                shouldWrapText: true,
                isIconDimmed: !item.isAvailable
            )
        } trailingSwipe: {
            BrowseQuickActionButtons(actions: BrowseQuickAction.trashActions(for: item, store: store), style: .swipe)
        } contextMenu: {
            if !store.isSelecting {
                TrashItemMenu(item: item, store: store)
            }
        }
        .accessibilityActions {
            BrowseQuickActionButtons(
                actions: BrowseQuickAction.trashActions(for: item, store: store),
                style: .accessibility
            )
        }
    }

    private var sortSheet: some View {
        SortSheet(
            options: TrashSortOption.sheetOptions,
            sortOption: store.sortOption,
            sortDirection: store.sortDirection,
            onSelectOption: { store.send(.sortChanged($0, store.sortDirection), animation: DSMotion.listChange) },
            onSelectDirection: { store.send(.sortChanged(store.sortOption, $0), animation: DSMotion.listChange) },
            onDismiss: { isSortSheetPresented = false }
        )
    }

    private var textBinding: Binding<Bool> {
        .shown(store.text.isPresented, onDismiss: { store.send(.textDismissed) })
    }

    private var confirmationBinding: Binding<Bool> {
        .shown(store.confirmPhase != .idle)
    }

    private var confirmationAlert: DSAlertSheet {
        TrashConfirmation.alert(
            store.confirmation,
            isRunning: store.confirmPhase.isRunning,
            onConfirm: { store.send(.confirmationConfirmed) },
            onDismiss: { store.send(.confirmationDismissed) }
        )
    }
}

#Preview("Loaded") {
    NavigationStack { TrashView(store: TrashPreviewData.trash()) }
}

#Preview("Loaded, dark, large type") {
    NavigationStack { TrashView(store: TrashPreviewData.trash()) }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Selecting") {
    NavigationStack {
        TrashView(store: TrashPreviewData.trash {
            $0.isSelecting = true
            $0.selectedIDs = ["t1"]
        })
    }
}

#Preview("Switched off with leftovers") {
    NavigationStack { TrashView(store: TrashPreviewData.trash { $0.isEnabled = false }) }
}

#Preview("Empty") {
    NavigationStack { TrashView(store: TrashPreviewData.trash { $0.items = [] }) }
}

#Preview("Loading") {
    NavigationStack {
        TrashView(store: TrashPreviewData.trash {
            $0.items = []
            $0.phase = .loading
        })
    }
}

#Preview("Failed") {
    NavigationStack {
        TrashView(store: TrashPreviewData.trash {
            $0.items = []
            $0.phase = .failed(L10n.Trash.loadFailed)
        })
    }
}

#Preview("Empty Trash confirmation") {
    NavigationStack {
        TrashView(store: TrashPreviewData.trash {
            $0.confirmation = .empty(TrashPreviewData.items)
            $0.confirmPhase = .confirming
        })
    }
}
