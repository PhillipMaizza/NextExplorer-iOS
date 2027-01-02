import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let rowHeight: CGFloat = PickerMetrics.rowHeight
    static let rowInset: CGFloat = .space12
    static let tileSize: CGFloat = PickerMetrics.tileSize
    static let headerTop: CGFloat = .space24
    static let footerVertical: CGFloat = .space16
}

struct DestinationPickerSheet: View {
    @Bindable var store: StoreOf<DestinationPickerFeature>
    let title: String
    let confirmTitle: String
    @FocusState private var isSearchFocused: Bool
    @FocusState private var isListFocused: Bool

    var body: some View {
        VStack(spacing: .zero) {
            header
            Hairline()
            HStack(spacing: .zero) {
                if store.showsSidebar {
                    PickerSidebar(
                        recentRows: store.sidebarRecentRows,
                        locationRows: store.sidebarLocationRows,
                        onRecent: { store.send(.recentButtonTapped($0)) },
                        onLocation: { store.send(.locationButtonTapped($0)) }
                    )
                    Hairline(.vertical)
                }
                VStack(spacing: .zero) {
                    PickerPathBar(
                        crumbs: store.crumbs,
                        isRefining: store.isRefiningSearch,
                        onCrumb: { store.send(.breadcrumbButtonTapped(path: $0)) }
                    )
                    Hairline()
                    ZStack(alignment: .top) {
                        boxContent
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .background(Color.regularField)
            }
            .frame(height: PickerMetrics.bodyHeight)
            Hairline()
            footer
        }
        .frame(width: PickerMetrics.sheetWidth)
        .animation(DSMotion.stateFade, value: store.showsSearchResults)
        .background {
            Group {
                Button(L10n.Browse.open) {
                    if let id = store.highlightedRow {
                        store.send(.rowOpened(id))
                    }
                }
                .keyboardShortcut(.downArrow, modifiers: .command)
                Button(L10n.Common.back) { store.send(.backButtonTapped) }
                    .keyboardShortcut(.upArrow, modifiers: .command)
                    .disabled(!store.canNavigateBack)
            }
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .sheet(item: $store.scope(state: \.newFolder, action: \.newFolder)) { folderStore in
            @Bindable var folder = folderStore
            PickerNewFolderDialog(
                name: $folder.name,
                folder: folder.state,
                onCancel: { store.send(.newFolder(.dismiss)) },
                onConfirm: { store.send(.newFolderConfirmed) }
            )
        }
        .task { store.send(.onAppear) }
    }

    private var header: some View {
        HStack(spacing: .space12) {
            if store.showsItems {
                PickerItemStack(items: store.items)
            } else if store.showsRestoreGuide {
                EmptyGuideTile(icon: IconKit.restore, size: .size32)
            }
            VStack(alignment: .leading, spacing: .space2) {
                Text(store.state.headerTitle(fallback: title)).type(.headline4)
                    .lineLimit(1)
                if store.showsItemNames {
                    Text(store.itemNamesLine)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: .space8)
            RegularSearchField(
                L10n.Common.search,
                text: $store.searchQuery.sending(\.searchQueryChanged),
                focus: $isSearchFocused
            )
            .frame(width: PickerMetrics.searchWidth)
        }
        .padding(.horizontal, .space24)
        .padding(.top, Metrics.headerTop)
        .padding(.bottom, .space16)
    }

    private var footer: some View {
        DialogButtons(
            confirmTitle: confirmTitle,
            isConfirmEnabled: store.canConfirm,
            isReturnConfirming: !isSearchFocused,
            onCancel: { store.send(.cancelButtonTapped) },
            onConfirm: { store.send(.confirmButtonTapped) }
        ) {
            if store.showsNewFolderButton {
                Button { store.send(.newFolderButtonTapped) } label: {
                    Label { Text(L10n.Browse.actionNewFolder) } icon: {
                        IconKit.newFolder.iconFrame(ActionMenuMetrics.iconSize)
                    }
                }
                .buttonStyle(.ds(.secondary, size: .small))
                .disabled(!store.canCreateFolder)
            }
            Text(store.statusMessage ?? "")
                .type(.body3(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.head)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .contentTransition(.opacity)
                .animation(DSMotion.stateFade, value: store.statusMessage)
        }
        .padding(.horizontal, .space24)
        .padding(.vertical, Metrics.footerVertical)
    }

    @ViewBuilder
    private var boxContent: some View {
        switch store.listDisplay {
        case .searching, .loading:
            DSSpinner(size: .small)
                .frame(maxHeight: .infinity)
                .regularDialogReveal()
        case let .searchFailed(message):
            failure(message) { store.send(.retryButtonTapped) }
                .regularDialogReveal()
        case .noSearchResults, .noFolderMatches:
            messageRow(store.noSearchMatchesMessage)
                .regularDialogReveal()
        case .searchResults:
            searchResultsList
                .regularDialogReveal()
        case let .failed(message):
            failure(message) { store.send(.retryButtonTapped) }
                .regularDialogReveal()
        case .noFolders:
            VStack(spacing: .zero) {
                messageRow(L10n.Browse.destinationPickerNoFolders)
                rootNotice.padding(.horizontal, .space16)
            }
            .regularDialogReveal()
        case .folders:
            foldersList
                .id(store.directoryPath)
                .regularDialogReveal()
        }
    }

    private var searchResultsList: some View {
        pickerList(store.searchResultRows)
    }

    @ViewBuilder
    private var rootNotice: some View {
        if store.showsRootNotice {
            DSNote(L10n.Uploads.destinationRootNotice, kind: .warning)
                .padding(.horizontal, Metrics.rowInset)
                .padding(.top, .space8)
                .padding(.bottom, .space12)
        }
    }

    private var foldersList: some View {
        let files = store.fileRowsBelowFolders
        return pickerList(store.folderRows, isLastRowDivided: !files.isEmpty) {
            ForEach(files) { file in
                PickerRow(name: file.name, detail: nil, isDirectory: false, showsChevron: false)
                    .padding(.horizontal, Metrics.rowInset)
                    .modifier(PadRowSeparator(isVisible: file.id != files.last?.id))
                    .opacity(.opacityHalf)
                    .accessibilityAddTraits(.isStaticText)
            }
            rootNotice
        }
    }

    private func pickerList(
        _ rows: [RegularPickerRow],
        isLastRowDivided: Bool = false,
        @ViewBuilder footer: @escaping () -> some View = { EmptyView() }
    ) -> some View {
        PickerList(
            rows: rows,
            isLastRowDivided: isLastRowDivided,
            selection: store.highlightedRow,
            isFocused: $isListFocused,
            onSelect: { store.send(.rowSelected($0)) },
            onOpen: { store.send(.rowDoubleClicked($0.id)) },
            label: { row in
                PickerRow(
                    name: row.name,
                    detail: row.detail,
                    isDirectory: row.isDirectory,
                    showsChevron: row.showsChevron,
                    isSelected: row.id == store.highlightedRow,
                    glyph: row.glyph
                )
            },
            footer: footer
        )
    }

    private func failure(_ message: String, retry: @escaping () -> Void) -> some View {
        #if os(iOS)
            EmptyGuide(title: L10n.Common.loadFailedTitle) {
                EmptyGuideTile(icon: IconKit.error, tone: .negative)
            } detail: {
                GuideBody(message)
            } actions: {
                GuideButton(L10n.Common.retry, action: retry)
            }
        #else
            DSNote(message, kind: .error, actionTitle: L10n.Common.retry, action: retry)
                .padding(.horizontal, .space16)
                .padding(.top, .space12)
        #endif
    }

    private func messageRow(_ message: String) -> some View {
        Text(message)
            .type(.body2(.regular), style: .secondary)
            .lineLimit(2)
            .padding(.horizontal, Metrics.rowInset)
            .frame(maxWidth: .infinity, minHeight: Metrics.rowHeight, alignment: .leading)
    }
}

@MainActor
func previewStore(_ state: DestinationPickerFeature.State) -> StoreOf<DestinationPickerFeature> {
    Store(initialState: state) { DestinationPickerFeature() } withDependencies: {
        $0.filesClient = .previewValue
    }
}

let previewServer = SampleServer.cloudURL

#Preview("Move") {
    DestinationPickerSheet(
        store: previewStore(DestinationPickerFeature.State(
            serverURL: previewServer,
            items: [FileItem(
                name: SampleName.reportPDF,
                path: SampleName.documents,
                dateModified: Date(),
                size: 1_024,
                kind: "pdf"
            )]
        )),
        title: L10n.Browse.destinationPickerMoveTitle,
        confirmTitle: L10n.Browse.destinationPickerConfirmMove
    )
}

#Preview("Short term filters by name") {
    var state = DestinationPickerFeature.State(serverURL: previewServer, uploadStartingAt: "")
    state.searchQuery = "P"
    return DestinationPickerSheet(
        store: previewStore(state),
        title: L10n.Uploads.destinationTitle,
        confirmTitle: L10n.Uploads.destinationConfirm
    )
}

#Preview("Upload") {
    DestinationPickerSheet(
        store: previewStore(DestinationPickerFeature.State(
            serverURL: previewServer,
            uploadStartingAt: SampleName.documents
        )),
        title: L10n.Uploads.destinationTitle,
        confirmTitle: L10n.Uploads.destinationConfirm
    )
}

#Preview("Load failed") {
    DestinationPickerSheet(
        store: Store(initialState: DestinationPickerFeature.State(
            serverURL: previewServer,
            uploadStartingAt: SampleName.documents
        )) { DestinationPickerFeature() } withDependencies: {
            $0.filesClient = .previewValue
            $0.filesClient.browse = { _, _ in throw FilesClientError.offline }
        },
        title: L10n.Browse.destinationPickerMoveTitle,
        confirmTitle: L10n.Browse.destinationPickerConfirmMove
    )
}
