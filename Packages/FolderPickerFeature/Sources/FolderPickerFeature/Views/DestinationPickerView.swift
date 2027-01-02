import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Constants {
    static let rowIconSize: CGFloat = .size32
    static let chevronSize: CGFloat = .size16
    /// Uneven placeholder widths, so the redacted rows do not line up as one flat column.
    static let skeletonNames = [7, 12, 5, 10, 8, 14].map { String(repeating: "M", count: $0) }
}

/// The folder chooser for "Move" and "Upload": a modal sheet either way (for Upload it sits
/// over the review sheet). Drills the same folder tree as Browse (folders only), hands the
/// chosen path back on confirm. Grouped list, checkmark to confirm, the same breadcrumb bar
/// Browse uses.
public struct DestinationPickerView: View {
    @Bindable var store: StoreOf<DestinationPickerFeature>
    @Environment(\.isRegularLayout) private var isRegularLayout

    public init(store: StoreOf<DestinationPickerFeature>) {
        self.store = store
    }

    public var body: some View {
        #if os(macOS)
            DestinationPickerSheet(store: store, title: store.purpose.title, confirmTitle: store.purpose.confirmTitle)
        #else
            if isRegularLayout {
                DestinationPickerSheet(
                    store: store,
                    title: store.purpose.title,
                    confirmTitle: store.purpose.confirmTitle
                )
                .pickerCard()
            } else {
                NavigationStack { pickerBody }
            }
        #endif
    }

    #if os(iOS)
        private var pickerBody: some View {
            content
                .scrollContentBackground(.hidden)
                .background(Color.backgroundPrimary)
                .navigationTitle(store.navigationTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        PickerTitle(title: store.navigationTitle, folder: store.openFolderName)
                    }
                    if store.canNavigateBack {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { store.send(.backButtonTapped) } label: {
                                IconKit.back
                                    .resizable()
                                    .scaledToFit()
                                    .foregroundStyle(Color.primaryDS)
                                    .frame(width: Constants.chevronSize, height: Constants.chevronSize)
                            }
                            .accessibilityLabel(L10n.Common.back)
                        }
                    }
                    DismissToolbarItem(L10n.Common.close) { store.send(.cancelButtonTapped) }
                }
                .pinnedSearch(
                    text: $store.searchQuery.sending(\.searchQueryChanged),
                    isPending: store.isRefiningSearch
                )
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 0) {
                        if !store.isSearchTermTooShort, let refusalMessage = store.phoneRefusalMessage {
                            PickerRefusalLine(message: refusalMessage)
                        }
                        if store.isSearchTermTooShort {
                            Text(SearchHint.tooShort)
                                .type(.body3(.regular), style: .secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, .space16)
                                .padding(.vertical, .space12)
                                .background(Color.backgroundPrimary)
                        }
                        if !store.directoryPath.isEmpty {
                            BrowseBreadcrumbBar(directoryPath: store.directoryPath) { path, _ in
                                store.send(.breadcrumbButtonTapped(path: path))
                            }
                        }
                        Group {
                            if store.needsRestoreFolder {
                                Text(L10n.Trash.openFolderToRestore)
                                    .type(.body2(.regular), style: .secondary)
                                    .frame(maxWidth: .infinity, minHeight: .size48)
                            } else {
                                Button(store.purpose.confirmTitle) { store.send(.confirmButtonTapped) }
                                    .buttonStyle(.ds(.primary, width: .full))
                                    .disabled(!store.canConfirm)
                            }
                        }
                        .padding(.horizontal, .space16)
                        .padding(.vertical, .space8)
                    }
                    .dsBottomBarBackground()
                }
                .animation(DSMotion.stateFade, value: store.phoneRefusalMessage)
                .dsSheet(item: $store.scope(state: \.newFolder, action: \.newFolder)) { folderStore in
                    @Bindable var folder = folderStore
                    PickerNewFolderSheet(
                        name: $folder.name,
                        folder: folder.state,
                        onCancel: { store.send(.newFolder(.dismiss)) },
                        onConfirm: { store.send(.newFolderConfirmed) }
                    )
                }
                .task { store.send(.onAppear) }
        }

        @ViewBuilder
        private var content: some View {
            switch store.phoneListDisplay {
            case .searching:
                // Placeholder folder rows for the answer to come, not a second spinner.
                DSGroupedList {
                    ForEach(Array(Constants.skeletonNames.enumerated()), id: \.offset) { _, name in
                        folderRow(name, subtitle: name)
                            .redacted(reason: .placeholder)
                            .glowing()
                    }
                }
                .listStyle(.insetGrouped)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            case .loading:
                DSSpinner()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .failed(message):
                EmptyStateView(icon: IconKit.error, message: message) {
                    store.send(.retryButtonTapped)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .searchFailed(message):
                EmptyStateView(icon: IconKit.error, message: message) { store.send(.retryButtonTapped) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .noFolders:
                DSGroupedList { newFolderSection }
                    .listStyle(.insetGrouped)
                    .overlay {
                        EmptyStateView(icon: IconKit.folder, message: L10n.Browse.destinationPickerNoFolders)
                            .allowsHitTesting(false)
                    }
            case .noFolderMatches, .noSearchResults:
                EmptyStateView(icon: IconKit.search, message: store.noSearchMatchesMessage)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .searchResults:
                DSGroupedList {
                    ForEach(store.phoneSearchRows) { row in
                        openButton(row)
                    }
                }
                .listStyle(.insetGrouped)
            case .folders:
                DSGroupedList {
                    newFolderSection
                    if store.directoryPath.isEmpty {
                        recentsSection
                        foldersSection
                    } else {
                        foldersSection
                        recentsSection
                    }
                    if store.showsLocationsSection {
                        Section {
                            ForEach(store.phoneLocationRows) { row in
                                Button { store.send(.locationButtonTapped(row.id)) } label: { folderRow(row) }
                            }
                        } header: {
                            DSFieldLabel(L10n.Browse.destinationPickerLocations).listTitleEdge()
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }

        private func openButton(_ row: PickerFolderRow) -> some View {
            Button { store.send(.rowOpened(row.id)) } label: { folderRow(row) }
        }

        @ViewBuilder
        private var foldersSection: some View {
            let rows = store.phoneFolderRows
            if !rows.isEmpty {
                Section {
                    ForEach(rows) { row in
                        openButton(row)
                    }
                } header: {
                    if let title = store.phoneFoldersTitle {
                        DSFieldLabel(title).listTitleEdge()
                    }
                }
            }
        }

        @ViewBuilder
        private var recentsSection: some View {
            if store.showsRecentsSection {
                Section {
                    ForEach(store.phoneRecentRows) { row in
                        Button { store.send(.recentButtonTapped(row.id)) } label: { folderRow(row) }
                    }
                } header: {
                    DSFieldLabel(L10n.Browse.destinationPickerRecent).listTitleEdge()
                }
            }
        }

        @ViewBuilder
        private var newFolderSection: some View {
            if store.canCreateFolder {
                Section {
                    DSNavigationRow(
                        title: L10n.Browse.actionNewFolder,
                        icon: IconKit.newFolder,
                        accessory: .none,
                        role: .accent
                    ) {
                        store.send(.newFolderButtonTapped)
                    }
                }
            }
        }

        private func folderRow(_ row: PickerFolderRow) -> some View {
            folderRow(row.title, subtitle: row.subtitle, icon: row.glyph)
        }

        private func folderRow(_ name: String, subtitle: String?, icon: Image = IconKit.folderFill) -> some View {
            HStack(spacing: .space12) {
                FolderTile(size: Constants.rowIconSize, glyph: icon)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(name)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(1)
                            .truncationMode(.head)
                    }
                }
                Spacer()
                DSChevron()
            }
            .contentShape(Rectangle())
        }
    #endif
}

#if DEBUG
    #Preview("Short term filters by name") {
        var state = DestinationPickerFeature.State.previewSample()
        state.searchQuery = "P"
        return DestinationPickerView(
            store: Store(initialState: state) {
                DestinationPickerFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }

    #Preview("Refining a search") {
        var state = DestinationPickerFeature.State.previewSample()
        state.searchQuery = "Pho"
        state.searchPhase = .loading
        state.searchResults = [SearchResultItem(name: SampleName.photos, path: "Media", kind: "dir")]
        return DestinationPickerView(store: Store(initialState: state) { EmptyReducer() })
    }

    #Preview("Searching") {
        var state = DestinationPickerFeature.State.previewSample()
        state.searchQuery = "Pho"
        state.searchPhase = .loading
        return DestinationPickerView(store: Store(initialState: state) { EmptyReducer() })
    }

    #Preview("Search failed") {
        var state = DestinationPickerFeature.State.previewSample()
        state.searchQuery = "Pho"
        state.searchPhase = .failed(L10n.Browse.searchFailed)
        return DestinationPickerView(store: Store(initialState: state) { EmptyReducer() })
    }

    #Preview("Recent destinations") {
        var state = DestinationPickerFeature.State.previewSample()
        state.recents = ["Documents/Projects", "Media/Photos"]
        return DestinationPickerView(
            store: Store(initialState: state) {
                DestinationPickerFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }

    #Preview("Folders") {
        DestinationPickerView(
            store: Store(
                initialState: DestinationPickerFeature.State(
                    serverURL: SampleServer.exampleURL,
                    items: [FileItem(
                        name: SampleName.reportPDF,
                        path: SampleName.documents,
                        dateModified: .now,
                        size: 0,
                        kind: "pdf"
                    )]
                )
            ) {
                DestinationPickerFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }
#endif
