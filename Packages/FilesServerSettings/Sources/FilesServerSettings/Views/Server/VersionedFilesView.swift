import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

private enum Constants {
    static let expandedChevronDegrees: Double = 180
}

/// Admin list of every file that has a history, pushed from the Settings admin section. Mirrors the
/// web client's `SettingsFileVersions.vue`.
public struct VersionedFilesView: View {
    @Bindable var store: StoreOf<VersionedFilesFeature>

    public init(store: StoreOf<VersionedFilesFeature>) {
        self.store = store
    }

    public var body: some View {
        ServerSettingsPage(
            title: L10n.VersionedFiles.navigationTitle,
            subtitle: L10n.VersionedFiles.subtitle,
            unavailableMessage: L10n.VersionedFiles.unavailable,
            isUnavailable: store.isNoAccess,
            failureMessage: store.phase.errorMessage,
            errorMessage: store.listError,
            errorTitle: L10n.Common.loadFailedTitle,
            isLoadingFirstTime: store.phase == .loading && store.page == nil,
            onRefresh: { store.send(.refreshButtonTapped) },
            isRefreshing: store.isReloading,
            onAppear: { store.send(.onAppear) }
        ) {
            searchField
            summary
            filesList
            pager
        }
        .versionedFilesDeleteAlert(store)
    }

    // MARK: Summary and filters

    @ViewBuilder
    private var summary: some View {
        if let page = store.page {
            Text(L10n.VersionedFiles.summary(
                page.total,
                page.totalVersions,
                ServerSettingsFormat.bytes(page.totalBytes)
            ))
            .type(.body3(.regular), style: .secondary)
        }
    }

    private var searchField: some View {
        FilterSearchField(
            prompt: L10n.VersionedFiles.searchPlaceholder,
            query: $store.filter.query.sending(\.queryChanged),
            isNarrowed: store.filter.isNarrowed,
            onSubmit: { store.send(.searchSubmitted) },
            filters: { filterCards }
        )
    }

    @ViewBuilder
    private var filterCards: some View {
        if let zones = store.page?.zones, !zones.isEmpty {
            Card(L10n.VersionedFiles.zone) {
                ChoiceMenuRow(
                    selection: $store.filter.zoneID.sending(\.zoneFilterChanged),
                    valueTitle: zones.first { $0.id == store.filter.zoneID }.map(VersionedFileWords.zone)
                        ?? L10n.VersionedFiles.anyZone
                ) {
                    Text(L10n.VersionedFiles.anyZone).tag(String?.none)
                    ForEach(zones) { zone in
                        Text(VersionedFileWords.zone(zone)).tag(String?.some(zone.id))
                    }
                }
            }
        }
        Card(L10n.VersionedFiles.stateHeader) {
            ChoiceRowList(
                items: [VersionedFileState?.none] + VersionedFileState.allCases.map { Optional($0) },
                title: VersionedFileWords.state,
                isSelected: { store.filter.state == $0 },
                edges: .both,
                onSelect: { store.send(.stateFilterChanged($0)) }
            )
        }
        Card(L10n.VersionedFiles.sortHeader) {
            ChoiceRowList(
                items: VersionedFileSort.allCases,
                title: VersionedFileWords.sort,
                isSelected: { store.filter.sort == $0 },
                edges: .both,
                onSelect: { store.send(.sortChanged($0)) }
            )
        }
    }

    // MARK: Files

    @ViewBuilder
    private var filesList: some View {
        if store.files.isEmpty, store.phase == .loaded {
            DSNote(L10n.VersionedFiles.none, kind: .warning)
        }
        ForEach(store.files) { file in
            fileCard(file)
        }
    }

    private func fileCard(_ file: VersionedFile) -> some View {
        Card {
            Button { store.send(.fileToggled(file.id)) } label: {
                HStack(alignment: .top, spacing: ServerSettingsMetrics.rowSpacing) {
                    VStack(alignment: .leading, spacing: .space4) {
                        Text(file.name).type(.body2(.semibold), style: .primaryOnSurface)
                        if !file.folder.isEmpty {
                            Text(file.folder).type(.body3(.regular), style: .secondary).monospaced()
                        }
                        Text(VersionedFileWords.zone(file.zone)).type(.body3(.regular), style: .secondary)
                        Text(VersionedFileWords.state(file.state)).type(
                            .body3(.semibold),
                            style: file.state.textStyle
                        )
                        Text(L10n.VersionedFiles.rowSummary(file.versions, ServerSettingsFormat.bytes(file.bytes)))
                            .type(.body3(.regular), style: .tertiary)
                        if let newest = ServerSettingsFormat.dateAndTime(iso: file.newest) {
                            Text(L10n.VersionedFiles.newest(newest)).type(.body3(.regular), style: .tertiary)
                        }
                    }
                    Spacer(minLength: ServerSettingsMetrics.rowSpacing)
                    IconKit.chevronDown
                        .foregroundStyle(Color.secondaryDS)
                        .rotationEffect(.degrees(
                            store.expanded.contains(file.id)
                                ? Constants.expandedChevronDegrees
                                : 0
                        ))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(store.expanded.contains(file.id) ? .isSelected : [])

            if store.expanded.contains(file.id) {
                detail(file)
            }
        }
    }

    @ViewBuilder
    private func detail(_ file: VersionedFile) -> some View {
        Divider()
        if let message = store.detailErrors[file.id] {
            DSNote(message, kind: .error)
        } else if let detail = store.details[file.id] {
            let byID = Dictionary(detail.versions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            ChoiceRowList(
                items: detail.versions.map(\.id),
                title: { byID[$0].map(versionTitle) ?? $0 },
                subtitle: { byID[$0].flatMap(VersionedFileWords.subtitle) },
                isSelected: { store.selection[file.id]?.contains($0) ?? false },
                indicator: .check,
                isDisabled: store.isWorking,
                onSelect: { store.send(.versionToggled(fileID: file.id, versionID: $0)) }
            )
            let count = store.selection[file.id]?.count ?? 0
            Button(count == 0 ? L10n.VersionedFiles.deleteSelectedNone : L10n.VersionedFiles.deleteSelected(count)) {
                store.send(.deleteSelectedButtonTapped(fileID: file.id))
            }
            .buttonStyle(.ds(.secondary, width: .full))
            .disabled(count == 0 || store.isWorking)
            Button {
                store.send(.deleteAllButtonTapped(fileID: file.id))
            } label: {
                DSButtonLabel(L10n.VersionedFiles.deleteAll, icon: IconKit.delete)
            }
            .buttonStyle(.ds(.failure, width: .full, isLoading: store.isWorking))
            .disabled(store.isWorking)
        } else {
            DSSpinner()
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: Paging

    @ViewBuilder
    private var pager: some View {
        if let page = store.page, page.total > 0 {
            VStack(spacing: ServerSettingsMetrics.rowSpacing) {
                Text(L10n.VersionedFiles.pageRange(page.firstShown, page.lastShown, page.total))
                    .type(.body3(.regular), style: .secondary)
                HStack(spacing: ServerSettingsMetrics.rowSpacing) {
                    Button(L10n.VersionedFiles.previous) {
                        store.send(.previousPageButtonTapped)
                    }
                    .buttonStyle(.ds(.secondary, width: .full))
                    .disabled(!page.hasPrevious || store.isReloading)
                    Button(L10n.VersionedFiles.next) {
                        store.send(.nextPageButtonTapped)
                    }
                    .buttonStyle(.ds(.secondary, width: .full))
                    .disabled(!page.hasNext || store.isReloading)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Words

    private func versionTitle(_ version: FileVersion) -> String {
        "\(ServerSettingsFormat.dateAndTime(version.modifiedAt))\(InspectorMetrics.separator)\(version.sizeLine)"
    }
}

enum PreviewVersions {
    static let zone = VersionedZone(id: "z1", name: SampleName.photos)
    static let files = [
        VersionedFile(
            id: "f1",
            name: "report.docx",
            folder: "Work",
            versions: 3,
            bytes: 4_200_000,
            newest: "2026-11-11T07:00:00.000Z",
            zone: zone
        ),
        VersionedFile(id: "f2", name: "lost.txt", state: .orphaned, versions: 1, bytes: 900, zone: zone),
    ]
    static let page = VersionedFilesPage(files: files, total: 2, totalBytes: 4_200_900, totalVersions: 4, zones: [zone])
    static let detail = VersionedFileDetail(versions: [
        FileVersion(
            id: "v1",
            size: 1_400_000,
            modifiedAt: Date(timeIntervalSince1970: 1_700_000_000),
            capturedAt: Date(timeIntervalSince1970: 1_700_000_100)
        ),
        FileVersion(
            id: "v2",
            size: 1_300_000,
            modifiedAt: Date(timeIntervalSince1970: 1_699_000_000),
            capturedAt: Date(timeIntervalSince1970: 1_699_000_100)
        ),
    ])
}

@MainActor
private func versionsPreview(
    page: VersionedFilesPage? = PreviewVersions.page,
    phase: DataPhase = .loaded,
    expanded: Bool = false,
    confirming: Bool = false
) -> some View {
    NavigationStack {
        VersionedFilesView(store: Store(initialState: {
            var state = VersionedFilesFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.page = page
            state.phase = phase
            if expanded {
                state.expanded = ["f1"]
                state.details = ["f1": PreviewVersions.detail]
                state.selection = ["f1": ["v1"]]
            }
            if confirming {
                state.confirmation = .selected(fileID: "f1", versionIDs: ["v1"])
            }
            return state
        }()) { VersionedFilesFeature() } withDependencies: {
            $0.filesClient.fetchVersionedFiles = { _, _, _, _ in
                if case .failed = phase {
                    throw FilesClientError.offline
                }
                return page ?? VersionedFilesPage()
            }
            $0.filesClient.fetchVersionedFile = { _, _ in PreviewVersions.detail }
        })
    }
}

#Preview("Files with history") {
    versionsPreview()
}

#Preview("Open history with a selection") {
    versionsPreview(expanded: true)
}

#Preview("Confirm delete") {
    versionsPreview(expanded: true, confirming: true)
}

#Preview("Empty") {
    versionsPreview(page: VersionedFilesPage())
}

#Preview("Failed") {
    versionsPreview(page: nil, phase: .failed(ServerSettingsPreview.errorMessage))
}

extension View {
    func versionedFilesDeleteAlert(_ store: StoreOf<VersionedFilesFeature>) -> some View {
        dsAlert(isPresented: .shown(store.confirmation != nil)) {
            DSAlertSheet(
                icon: .delete,
                title: Self.versionedFilesConfirmationTitle(store),
                message: L10n.VersionedFiles.confirmMessage,
                confirmTitle: L10n.VersionedFiles.confirmDelete,
                role: .destructive,
                onConfirm: { store.send(.confirmationConfirmed) },
                onDismiss: { store.send(.confirmationCancelled) }
            )
        }
    }

    private static func versionedFilesConfirmationTitle(_ store: StoreOf<VersionedFilesFeature>) -> String {
        switch store.confirmation {
        case let .all(fileID):
            L10n.VersionedFiles.confirmAllTitle(store.files.first { $0.id == fileID }?.name ?? "")
        case let .selected(_, versionIDs):
            L10n.VersionedFiles.confirmSomeTitle(versionIDs.count)
        case .none:
            ""
        }
    }
}
