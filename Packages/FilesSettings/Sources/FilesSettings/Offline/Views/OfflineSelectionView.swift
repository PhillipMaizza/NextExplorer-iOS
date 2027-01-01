import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI

private enum Constants {
    static let rowIconSize: CGFloat = .size32
    static let chevronSize: CGFloat = .size16
    static let selectionSize: CGFloat = .size24
}

/// Multi select browser for choosing what to keep available offline. Drills the same tree as
/// Browse, shows files and folders, and sums a running size estimate for the current selection.
/// Confirming hands the chosen roots back to Settings.
struct OfflineSelectionView: View {
    @Bindable var store: StoreOf<OfflineSelectionFeature>
    @Environment(\.screen) private var screen

    private var navigationTitle: String {
        store.directoryPath.isEmpty
            ? L10n.Offline.selectionTitle
            : (store.directoryPath as NSString).lastPathComponent
    }

    var body: some View {
        NavigationStack { pickerBody }
    }

    private var pickerBody: some View {
        content
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if store.canNavigateBack {
                    ToolbarItem(placement: .topBarLeading) {
                        toolbarButton(icon: IconKit.back, label: L10n.Common.back) { store.send(.backButtonTapped) }
                    }
                }
                if screen == .phone || !store.canNavigateBack {
                    DismissToolbarItem(L10n.Common.close) { store.send(.cancelButtonTapped) }
                }
            }
            .pinnedSearch(text: $store.searchQuery.sending(\.searchQueryChanged))
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if !store.directoryPath.isEmpty {
                        BrowseBreadcrumbBar(directoryPath: store.directoryPath) { path, _ in
                            store.send(.breadcrumbButtonTapped(path: path))
                        }
                    }
                    selectionFooter
                }
                .dsBottomBarBackground()
            }
            .task { store.send(.onAppear) }
    }

    private func toolbarButton(icon: Image, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            icon
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.primaryDS)
                .frame(width: Constants.chevronSize, height: Constants.chevronSize)
        }
        .accessibilityLabel(label)
    }

    private var emptyGuide: some View {
        #if os(iOS)
            ListGuideView(guide: .offline)
                .environment(\.showBrowse, nil)
        #else
            EmptyStateView(icon: IconKit.folder, message: L10n.Offline.selectionEmpty)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        #endif
    }

    @ViewBuilder
    private var content: some View {
        if store.phase == .loading, store.items.isEmpty {
            itemList {
                ForEach(Self.placeholders) { item in
                    OfflineSelectionRow(
                        item: item,
                        isSelected: false,
                        onToggle: {},
                        onDrill: {}
                    )
                    .skeletonRow(isFirst: item.id == Self.placeholders.first?.id)
                }
            }
        } else if let errorMessage = store.phase.errorMessage {
            EmptyStateView(icon: IconKit.error, message: errorMessage) { store.send(.retryButtonTapped) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if store.items.isEmpty {
            emptyGuide
        } else if store.shownItems.isEmpty {
            EmptyStateView(icon: IconKit.search, message: L10n.EmptyState.noSearchMatches(store.searchQuery))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            itemList {
                ForEach(store.shownItems) { item in
                    OfflineSelectionRow(
                        item: item,
                        isSelected: store.selection[item.id] != nil,
                        isAlreadyOffline: store.alreadyOfflineIDs.contains(item.id),
                        onToggle: { store.send(.selectionToggled(item)) },
                        onDrill: item
                            .isDirectory
                            ? { store.send(.folderButtonTapped(item)) }
                            : { store.send(.selectionToggled(item)) }
                    )
                }
            }
        }
    }

    private static let placeholders = [6, 12, 4, 9].map { length in
        FileItem(
            name: SkeletonEntry.text(length),
            path: "",
            dateModified: FileItem.unknownDate,
            size: .zero,
            kind: FileItem.directoryKind
        )
    }

    private func itemList(@ViewBuilder _ rows: () -> some View) -> some View {
        DSGroupedList {
            rows()
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.backgroundPrimary)
    }

    private var selectionFooter: some View {
        VStack(spacing: .space12) {
            HStack {
                Text(L10n.Offline.selectionEstimate)
                    .type(.body3(.regular), style: .secondary)
                Spacer()
                Text(estimateText)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
            if store.isOverFreeSpace {
                DSNote(L10n.Offline.selectionInsufficientSpace, kind: .error)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(L10n.Offline.selectionDownload, action: { store.send(.confirmButtonTapped) })
                .buttonStyle(.ds(.primary, width: .full))
                .disabled(!store.canConfirm || store.isOverFreeSpace)
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space8)
    }

    private var estimateText: String {
        let size = FileSizeFormat.string(store.estimatedBytes)
        return store.isEstimating ? "\(size)…" : size
    }
}

/// One row in the offline chooser: a selection glyph, an icon, the name (with a size for files), and
/// a drill chevron for folders. Tapping the glyph toggles selection; tapping the row body drills into
/// a folder or toggles a file.
private struct OfflineSelectionRow: View {
    let item: FileItem
    let isSelected: Bool
    /// Already downloaded for offline use: shown pre checked, dimmed to 50%, and not tappable.
    var isAlreadyOffline: Bool = false
    let onToggle: () -> Void
    let onDrill: () -> Void

    private static let alreadyOfflineOpacity: Double = .opacityHalf

    var body: some View {
        HStack(spacing: .space12) {
            Button(action: onToggle) {
                DSSelectionIndicator(isSelected: isSelected || isAlreadyOffline, size: Constants.selectionSize)
            }
            .buttonStyle(.plain)
            .disabled(isAlreadyOffline)
            .accessibilityLabel(item.name)
            .accessibilityValue(isAlreadyOffline ? L10n.Offline.badgeAvailable : "")
            .accessibilityAddTraits(isSelected || isAlreadyOffline ? .isSelected : [])

            Button(action: onDrill) {
                rowContent
            }
            .buttonStyle(.plain)
            // A pinned file can't be re selected, but a folder is still drillable to reach files
            // deeper in it, so only files are made non tappable here.
            .disabled(isAlreadyOffline && !item.isDirectory)
        }
        .opacity(isAlreadyOffline ? Self.alreadyOfflineOpacity : 1)
        .contentShape(Rectangle())
    }

    private var rowContent: some View {
        HStack(spacing: .space12) {
            FileTile(item: item, size: Constants.rowIconSize)
            VStack(alignment: .leading, spacing: .space2) {
                Text(item.name)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .lineLimit(1)
                if !item.isDirectory {
                    Text(FileSizeFormat.string(item.size))
                        .type(.body3(.regular), style: .secondary)
                }
            }
            Spacer()
            if item.isDirectory {
                DSChevron()
            }
        }
        .contentShape(Rectangle())
    }
}

#Preview("Selection") {
    OfflineSelectionView(
        store: Store(
            initialState: OfflineSelectionFeature.State(
                serverURL: SampleServer.exampleURL
            )
        ) {
            OfflineSelectionFeature()
        } withDependencies: {
            $0.filesClient = .previewValue
        }
    )
}
