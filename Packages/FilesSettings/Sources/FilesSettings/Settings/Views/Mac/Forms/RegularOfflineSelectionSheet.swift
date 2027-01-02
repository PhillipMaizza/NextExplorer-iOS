import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import FolderPickerFeature
import Localization
import SwiftUI

private enum Metrics {
    static let alreadyOfflineOpacity: Double = .opacityHalf
    static let rowHeight: CGFloat = .size56
    static let tileSize: CGFloat = .size32
    static let lineInset: CGFloat = .space12 + .size20 + .space12 + tileSize + .space8
}

struct RegularOfflineSelectionSheet: View {
    let store: StoreOf<OfflineSelectionFeature>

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
                    onLocation: { store.send(.locationButtonTapped($0)) }
                )
                Hairline(.vertical)
                VStack(spacing: .zero) {
                    PickerPathBar(
                        crumbs: PathCrumb.trail(for: store.directoryPath),
                        isRefining: false,
                        onCrumb: { store.send(.breadcrumbButtonTapped(path: $0)) }
                    )
                    Hairline()
                    list
                }
                .background(Color.regularField)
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
                            .padding(.leading, Metrics.lineInset)
                            .padding(.trailing, .space16)
                    }
                }
            }
            .padding(.horizontal, .space16)
            .animation(DSMotion.stateFade, value: store.directoryPath)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { overlay }
    }

    private func row(_ item: FileItem) -> some View {
        let isOffline = store.state.isAlreadyOffline(item)
        let isSelected = store.state.isSelected(item) || isOffline
        return HStack(spacing: .space12) {
            Button { store.send(.selectionToggled(item)) } label: {
                DSSelectionIndicator(isSelected: isSelected)
                    .dsMinimumHitTarget()
            }
            .buttonStyle(DSPressableButtonStyle())
            .disabled(isOffline)
            .accessibilityLabel(item.name)
            .accessibilityValue(isOffline ? L10n.Offline.badgeAvailable : "")
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            Button {
                if item.isDirectory {
                    store.send(.folderButtonTapped(item))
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
        .regularListRow(isSelected: false)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: .space8) {
            if store.isOverFreeSpace {
                DSNote(L10n.Offline.selectionInsufficientSpace, kind: .error)
                    .regularDialogReveal()
            }
            DialogButtons(
                confirmTitle: L10n.Browse.actionKeepOffline,
                isConfirmEnabled: store.canConfirm && !store.isOverFreeSpace,
                onCancel: { store.send(.cancelButtonTapped) },
                onConfirm: { store.send(.confirmButtonTapped) }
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
            DSSpinner(size: .small)
                .regularDialogReveal()
        } else if let errorMessage = store.phase.errorMessage {
            DSNote(errorMessage, kind: .error, actionTitle: L10n.Common.retry) { store.send(.retryButtonTapped) }
                .regularDialogReveal()
        } else if store.items.isEmpty, store.phase == .loaded {
            Text(L10n.Offline.selectionEmpty)
                .foregroundStyle(Color.secondaryDS)
                .regularDialogReveal()
        }
    }

    private var estimate: some View {
        HStack(spacing: .space4) {
            Text(L10n.Offline.selectionEstimate)
                .type(.body3(.regular))
                .foregroundStyle(Color.secondaryDS)
            Text(estimateText)
                .type(.body3(.semibold))
                .foregroundStyle(Color.regularChromeText)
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
    RegularOfflineSelectionSheet(store: Store(initialState: PreviewOfflineItems.loaded) { EmptyReducer() })
}

#Preview("Folder") {
    RegularOfflineSelectionSheet(store: Store(initialState: OfflineSelectionFeature.State(
        serverURL: ServerSettingsPreview.serverURL
    )) { OfflineSelectionFeature() } withDependencies: { $0.filesClient = .previewValue })
}

#Preview("Loading") {
    RegularOfflineSelectionSheet(store: Store(initialState: OfflineSelectionFeature.State(
        serverURL: ServerSettingsPreview.serverURL
    )) { EmptyReducer() })
}
