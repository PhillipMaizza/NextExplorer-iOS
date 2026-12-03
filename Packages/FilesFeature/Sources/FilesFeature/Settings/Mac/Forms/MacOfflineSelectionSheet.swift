import ComposableArchitecture
import CoreModels
import DesignSystem
import FolderPickerFeature
import Localization
import SwiftUI

private enum Metrics {
    static let alreadyOfflineOpacity: Double = .opacityHalf
    static let rowHeight: CGFloat = .size56
    static let tileSize: CGFloat = .size32
}

struct MacOfflineSelectionSheet: View {
    let store: StoreOf<OfflineSelectionFeature>
    @Dependency(\.deviceStorage) private var deviceStorage

    var body: some View {
        #if os(iOS)
            sheet.pickerCard()
        #else
            sheet
        #endif
    }

    private var sheet: some View {
        VStack(spacing: .zero) {
            Text(L10n.Offline.selectionTitle)
                .type(.headline4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, .space24)
                .padding(.top, .space24)
                .padding(.bottom, .space16)
            Hairline()
            HStack(spacing: .zero) {
                PickerSidebar(
                    recents: [],
                    locations: store.locations,
                    activeLocation: store.activeLocation,
                    directoryPath: store.directoryPath,
                    rowHeight: Metrics.tileSize + 2 * .space8,
                    tileSize: Metrics.tileSize,
                    onRecent: { _ in },
                    onLocation: { store.send(.locationTapped($0)) }
                )
                Hairline(.vertical)
                VStack(spacing: .zero) {
                    PickerPathBar(
                        crumbs: PathCrumb.trail(for: store.directoryPath),
                        isRefining: false,
                        onCrumb: { store.send(.breadcrumbTapped(path: $0)) }
                    )
                    Hairline()
                    list
                }
                .background(Color.macField)
            }
            .frame(height: PickerMetrics.bodyHeight)
            Hairline()
            footer
        }
        .frame(width: PickerMetrics.sheetWidth)
        .task { store.send(.onAppear) }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: .zero) {
                ForEach(store.items) { item in
                    row(item)
                    if item.id != store.items.last?.id {
                        Hairline()
                            .padding(.leading, .space12)
                    }
                }
            }
            .animation(DSMotion.stateFade, value: store.directoryPath)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { overlay }
    }

    private func row(_ item: FileItem) -> some View {
        let isOffline = store.state.isAlreadyOffline(item)
        let isSelected = store.state.isSelected(item) || isOffline
        return HStack(spacing: .space12) {
            Toggle(isOn: Binding(
                get: { isSelected },
                set: { _ in store.send(.selectionToggled(item)) }
            )) {
                EmptyView()
            }
            .toggleStyle(.macCheckbox)
            .disabled(isOffline)
            .accessibilityLabel(item.name)
            Button {
                if item.isDirectory {
                    store.send(.folderTapped(item))
                } else if !isOffline {
                    store.send(.selectionToggled(item))
                }
            } label: {
                PickerRow(
                    name: item.name,
                    detail: sizeText(item),
                    isDirectory: item.isDirectory,
                    showsChevron: item.isDirectory,
                    isSelected: isSelected,
                    icon: AnyView(FileTile(
                        item: item,
                        serverURL: store.serverURL,
                        size: Metrics.tileSize,
                        shouldShowPlayBadge: false
                    ))
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
        .frame(minHeight: Metrics.rowHeight)
        .opacity(isOffline ? Metrics.alreadyOfflineOpacity : 1)
        .macListRow(isSelected: false)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: .space8) {
            if isOverFreeSpace {
                Text(L10n.Offline.selectionInsufficientSpace)
                    .type(.body3(.regular), style: .error)
                    .macDialogReveal()
            }
            DialogButtons(
                confirmTitle: L10n.Offline.selectionDownload,
                isConfirmEnabled: store.canConfirm && !isOverFreeSpace,
                onCancel: { store.send(.cancelTapped) },
                onConfirm: { store.send(.confirmTapped) }
            ) {
                estimate
            }
        }
        .padding(.horizontal, .space24)
        .padding(.vertical, .space16)
    }

    @ViewBuilder
    private var overlay: some View {
        if store.phase == .loading, store.items.isEmpty {
            RegularSpinner()
                .macDialogReveal()
        } else if let errorMessage = store.phase.errorMessage {
            VStack(spacing: .space8) {
                Text(errorMessage).foregroundStyle(Color.macChromeSecondary)
                Button(L10n.Common.retry) { store.send(.retryTapped) }
                    .buttonStyle(.macDS(.secondary, size: .small))
            }
            .macDialogReveal()
        } else if store.items.isEmpty, store.phase == .loaded {
            Text(L10n.Offline.selectionEmpty)
                .foregroundStyle(Color.macChromeSecondary)
                .macDialogReveal()
        }
    }

    private var estimate: some View {
        HStack(spacing: .space4) {
            Text(L10n.Offline.selectionEstimate)
                .type(.body3(.regular))
                .foregroundStyle(Color.macChromeSecondary)
            Text(estimateText)
                .type(.body3(.semibold))
                .foregroundStyle(Color.macChromeText)
                .monospacedDigit()
        }
    }

    private func sizeText(_ item: FileItem) -> String? {
        guard item.isDirectory else { return FileSizeFormat.string(item.size) }
        if store.estimatingPaths.contains(item.id) {
            return L10n.Common.loading
        }
        return store.folderSizes[item.id].map(FileSizeFormat.string)
    }

    private var estimateText: String {
        let size = FileSizeFormat.string(store.estimatedBytes)
        return store.isEstimating ? L10n.ellipsized(size) : size
    }

    private var isOverFreeSpace: Bool {
        !store.isEstimating && store.estimatedBytes > deviceStorage.freeBytes()
    }
}

enum PreviewOfflineItems {
    static let date = Date(timeIntervalSince1970: 1_767_225_600)
    static let items: IdentifiedArrayOf<FileItem> = [
        FileItem(name: "Albums", path: "Media", dateModified: date, size: 0, kind: FileItem.directoryKind),
        FileItem(
            name: "Podcast Episode 12.m4a",
            path: "Media",
            dateModified: date,
            size: 50_300_000,
            kind: "m4a"
        ),
        FileItem(name: "Song.mp3", path: "Media", dateModified: date, size: 7_300_000, kind: "mp3"),
        FileItem(name: "Trailer.mp4", path: "Media", dateModified: date, size: 94_400_000, kind: "mp4"),
    ]

    static var loaded: OfflineSelectionFeature.State {
        var state = OfflineSelectionFeature.State(serverURL: ServerSettingsPreview.serverURL)
        state.directoryPath = "Media"
        state.items = items
        state.phase = .loaded
        state.folderSizes = ["Media/Albums": 1_200_000_000]
        state.selection = ["Media/Song.mp3": items[2]]
        return state
    }
}

#Preview("Loaded") {
    MacOfflineSelectionSheet(store: Store(initialState: PreviewOfflineItems.loaded) { EmptyReducer() })
}

#Preview("Folder") {
    MacOfflineSelectionSheet(store: Store(initialState: OfflineSelectionFeature.State(
        serverURL: ServerSettingsPreview.serverURL
    )) { OfflineSelectionFeature() } withDependencies: { $0.filesClient = .previewValue })
}

#Preview("Loading") {
    MacOfflineSelectionSheet(store: Store(initialState: OfflineSelectionFeature.State(
        serverURL: ServerSettingsPreview.serverURL
    )) { EmptyReducer() })
}
