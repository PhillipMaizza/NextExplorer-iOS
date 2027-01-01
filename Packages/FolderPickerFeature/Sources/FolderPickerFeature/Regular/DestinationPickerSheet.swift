import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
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

    @State private var selectedFolderID: FileItem.ID?
    @State private var selectedResultID: SearchResultItem.ID?

    private var showsItems: Bool {
        (store.purpose == .move || store.purpose == .copy || store.purpose == .upload) && !store.items.isEmpty
    }

    private var showsRootNotice: Bool {
        store.purpose == .upload && store.directoryPath.isEmpty && !store.showsSearchResults
    }

    private var headerTitle: String {
        store.purpose.headerTitle(itemCount: showsItems ? store.items.count : 0, fallback: title)
    }

    var body: some View {
        VStack(spacing: .zero) {
            header
            Hairline()
            HStack(spacing: .zero) {
                if !store.purpose.isPickingFile {
                    PickerSidebar(
                        recents: store.sidebarRecents,
                        locations: store.locations,
                        activeLocation: store.activeLocation,
                        directoryPath: store.directoryPath,
                        onRecent: { store.send(.recentTapped($0)) },
                        onLocation: { store.send(.locationTapped($0)) }
                    )
                    Hairline(.vertical)
                }
                VStack(spacing: .zero) {
                    PickerPathBar(
                        crumbs: store.crumbs,
                        isRefining: store.isRefiningSearch,
                        onCrumb: { store.send(.breadcrumbTapped(path: $0)) }
                    )
                    Hairline()
                    if showsRootNotice {
                        DSNote(L10n.Uploads.destinationRootNotice, kind: .info)
                            .padding(.horizontal, .space12)
                            .padding(.top, .space8)
                    }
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
            Button(L10n.Browse.open, action: openSelection)
                .keyboardShortcut(.downArrow, modifiers: .command)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .sheet(isPresented: newFolderBinding) {
            PickerNewFolderDialog(store: store)
        }
        .task { store.send(.onAppear) }
        .onChange(of: selectedFolderID) { _, id in store.send(.rowSelected(id)) }
        .onChange(of: selectedResultID) { _, id in store.send(.rowSelected(id)) }
        .onChange(of: store.searchQuery) {
            selectedFolderID = nil
            selectedResultID = nil
        }
        .onChange(of: store.directoryPath) { selectedFolderID = nil }
        .onChange(of: store.selectedFilePath) { _, path in
            if let path {
                selectedFolderID = path
            }
        }
        .onChange(of: store.selectedFolderPath) { _, path in
            if let path, !store.showsSearchResults {
                selectedFolderID = path
            }
        }
    }

    private var newFolderBinding: Binding<Bool> {
        Binding(
            get: { store.newFolder != nil },
            set: { isShown in
                if !isShown {
                    store.send(.newFolderCancelled)
                }
            }
        )
    }

    private var header: some View {
        HStack(spacing: .space12) {
            if showsItems {
                PickerItemStack(items: store.items)
            } else if store.purpose == .restore {
                EmptyGuideTile(icon: IconKit.restore, size: .size32)
            }
            VStack(alignment: .leading, spacing: .space2) {
                Text(headerTitle).type(.headline4).lineLimit(1)
                if showsItems, store.purpose != .upload {
                    Text(store.items.map(\.name).formatted(.list(type: .and)))
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: .space8)
            DSTextField(
                L10n.Common.search,
                text: $store.searchQuery.sending(\.searchQueryChanged),
                prompt: L10n.Common.search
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
            onCancel: { store.send(.cancelTapped) },
            onConfirm: { store.send(.confirmTapped) }
        ) {
            if !store.purpose.isPickingFile {
                Button { store.send(.newFolderTapped) } label: {
                    Label { Text(L10n.Browse.newFolderTitle) } icon: {
                        IconKit.newFolder.iconFrame(ActionMenuMetrics.iconSize)
                    }
                }
                .buttonStyle(.regularDS(.secondary, size: .small))
                .disabled(!store.canCreateFolder)
            }
            (status ?? Text(verbatim: ""))
                .type(.body3(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.head)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .contentTransition(.opacity)
                .animation(DSMotion.stateFade, value: statusKey)
        }
        .padding(.horizontal, .space24)
        .padding(.vertical, Metrics.footerVertical)
    }

    private var statusKey: String {
        "\(store.transferDestination)|\(String(describing: store.refusal))|\(store.isSearchTermTooShort)"
    }

    private var status: Text? {
        if store.isSearchTermTooShort {
            return Text(SearchHint.tooShort)
        }
        if let refusalMessage = store.refusalMessage {
            return Text(refusalMessage)
        }
        guard !store.purpose.isPickingFile, store.phase == .loaded else { return nil }
        guard !store.transferDestination.isEmpty else {
            return Text(L10n.Browse.destinationPickerChooseFolder)
        }
        return Text(L10n.Browse.destinationPickerInto(store.destinationTrail))
    }

    @ViewBuilder
    private var boxContent: some View {
        if store.showsSearchResults {
            if store.searchPhase == .loading, store.searchResults.isEmpty {
                DSSpinner(size: .small)
                    .frame(maxHeight: .infinity)
                    .regularDialogReveal()
            } else if let errorMessage = store.searchPhase.errorMessage {
                messageRow(errorMessage, isError: true)
                    .regularDialogReveal()
            } else if store.searchResults.isEmpty {
                messageRow(L10n.EmptyState.noSearchMatches(store.searchQuery))
                    .regularDialogReveal()
            } else {
                searchResultsList
                    .regularDialogReveal()
            }
        } else if store.phase == .loading, store.folders.isEmpty {
            DSSpinner(size: .small)
                .frame(maxHeight: .infinity)
                .regularDialogReveal()
        } else if let errorMessage = store.phase.errorMessage {
            messageRow(errorMessage, isError: true) { store.send(.retryTapped) }
                .regularDialogReveal()
        } else if store.folders.isEmpty, store.files.isEmpty {
            messageRow(L10n.Browse.destinationPickerNoFolders)
                .regularDialogReveal()
        } else if store.displayedFolders.isEmpty, !store.searchQuery.isEmpty {
            messageRow(L10n.EmptyState.noSearchMatches(store.searchQuery))
                .regularDialogReveal()
        } else {
            foldersList
                .id(store.directoryPath)
                .regularDialogReveal()
        }
    }

    private var searchResultsList: some View {
        PickerList(
            rows: Array(store.searchResults),
            selection: $selectedResultID,
            onOpen: { store.send(.searchResultTapped($0)) }
        ) { result in
            PickerRow(
                name: result.name,
                detail: result.path.isEmpty ? nil : PersonalSpace.trail(result.path),
                isDirectory: result.isDirectory,
                showsChevron: false,
                isSelected: result.id == selectedResultID
            )
        }
    }

    private var foldersList: some View {
        PickerList(
            rows: Array(store.displayedFolders),
            selection: $selectedFolderID,
            onOpen: open
        ) { folder in
            PickerRow(
                name: PersonalSpace.displayName(forSegment: folder.name, isFirstSegment: folder.path.isEmpty),
                detail: nil,
                isDirectory: folder.isDirectory,
                showsChevron: folder.isDirectory,
                isSelected: folder.id == selectedFolderID,
                glyph: folder.id == PersonalSpace.rootPath ? IconKit.person : IconKit.folderFill
            )
        } footer: {
            if store.searchQuery.isEmpty {
                ForEach(store.files) { file in
                    PickerRow(name: file.name, detail: nil, isDirectory: false, showsChevron: false)
                        .modifier(PadRowSeparator())
                        .padding(.horizontal, Metrics.rowInset)
                        .opacity(.opacityHalf)
                        .accessibilityAddTraits(.isStaticText)
                }
            }
        }
    }

    private func open(_ folder: FileItem) {
        if folder.isDirectory {
            store.send(.folderTapped(folder))
        } else {
            store.send(.rowSelected(folder.id))
            store.send(.confirmTapped)
        }
    }

    private func messageRow(_ message: String, isError: Bool = false, retry: (() -> Void)? = nil) -> some View {
        HStack(spacing: .space8) {
            Text(message)
                .type(.body2(.regular), style: isError ? .error : .secondary)
                .lineLimit(2)
            Spacer(minLength: .zero)
            if let retry {
                Button(L10n.Common.retry, action: retry)
                    .buttonStyle(.regularDS(.secondary, size: .small))
            }
        }
        .padding(.horizontal, Metrics.rowInset)
        .frame(minHeight: Metrics.rowHeight)
    }

    private func openSelection() {
        if store.showsSearchResults {
            if let id = selectedResultID, let result = store.searchResults[id: id] {
                store.send(.searchResultTapped(result))
            }
        } else if let id = selectedFolderID, let folder = store.folders[id: id], folder.isDirectory {
            store.send(.folderTapped(folder))
        }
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
