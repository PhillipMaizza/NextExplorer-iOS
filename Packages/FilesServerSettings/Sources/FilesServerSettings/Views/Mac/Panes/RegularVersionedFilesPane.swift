import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

public struct RegularVersionedFilesPane: View {
    @Bindable var store: StoreOf<VersionedFilesFeature>

    public init(store: StoreOf<VersionedFilesFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.isNoAccess,
            unavailableMessage: L10n.VersionedFiles.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading && store.page == nil,
            onAppear: { store.send(.onAppear) }
        ) {
            summary
            filters
            RegularVersionedFilesTable(store: store)
            if let error = store.listError {
                DSNote(error, kind: .error)
            }
            pager
        }
        .versionedFilesDeleteAlert(store)
    }

    @ViewBuilder
    private var summary: some View {
        if let page = store.page {
            HStack(spacing: .space4) {
                Text(
                    [
                        L10n.Browse.fileCount(page.total),
                        L10n.VersionedFiles.versionCount(page.totalVersions),
                        ServerSettingsFormat.bytes(page.totalBytes),
                    ].formatted(.list(type: .and, width: .narrow))
                )
                .type(.body2(.regular), style: .secondary)
                InfoButton(L10n.VersionedFiles.subtitle)
            }
        }
    }

    private var filters: some View {
        RegularFilterBar(
            prompt: L10n.VersionedFiles.searchPlaceholder,
            query: $store.filter.query.sending(\.queryChanged),
            isNarrowed: store.filter.isNarrowed,
            onSubmit: { store.send(.searchSubmitted) },
            onReset: { store.send(.filtersReset) },
            filters: { filterFields },
            trailing: { EmptyView() }
        )
        .disabled(store.isFilterDisabled)
    }

    @ViewBuilder
    private var filterFields: some View {
        if let zones = store.page?.zones, !zones.isEmpty {
            DialogField(L10n.VersionedFiles.zone) {
                DSPopup(
                    L10n.VersionedFiles.zone,
                    valueLabel: zones.first { $0.id == store.filter.zoneID }
                        .map(VersionedFileWords.zone) ?? L10n.VersionedFiles.anyZone,
                    selection: $store.filter.zoneID.sending(\.zoneFilterChanged),
                    shouldFillWidth: true
                ) {
                    Text(L10n.VersionedFiles.anyZone).tag(String?.none)
                    ForEach(zones) { zone in
                        Text(VersionedFileWords.zone(zone)).tag(String?.some(zone.id))
                    }
                }
            }
        }
        DialogField(L10n.VersionedFiles.stateHeader) {
            DSPopup(
                L10n.VersionedFiles.stateHeader,
                valueLabel: VersionedFileWords.state(store.filter.state),
                selection: $store.filter.state.sending(\.stateFilterChanged),
                shouldFillWidth: true
            ) {
                Text(L10n.VersionedFiles.anyState).tag(VersionedFileState?.none)
                ForEach(VersionedFileState.allCases, id: \.self) { state in
                    Text(VersionedFileWords.state(state)).tag(VersionedFileState?.some(state))
                }
            }
        }
        DialogField(L10n.Sort.sheetTitle) {
            DSPopup(
                L10n.Sort.sheetTitle,
                valueLabel: VersionedFileWords.sort(store.filter.sort),
                selection: $store.filter.sort.sending(\.sortChanged),
                shouldFillWidth: true
            ) {
                ForEach(VersionedFileSort.allCases, id: \.self) { sort in
                    Text(VersionedFileWords.sort(sort)).tag(sort)
                }
            }
        }
    }

    @ViewBuilder
    private var pager: some View {
        if let page = store.page, page.hasPrevious || page.hasNext {
            HStack(spacing: .space8) {
                Text(L10n.VersionedFiles.pageRange(page.firstShown, page.lastShown, page.total))
                    .type(.body2(.regular), style: .secondary)
                Spacer(minLength: .zero)
                Button(L10n.VersionedFiles.previous) { store.send(.previousPageButtonTapped) }
                    .buttonStyle(.ds(.secondary, size: .small))
                    .disabled(!page.hasPrevious || store.isReloading)
                Button(L10n.VersionedFiles.next) { store.send(.nextPageButtonTapped) }
                    .buttonStyle(.ds(.secondary, size: .small))
                    .disabled(!page.hasNext || store.isReloading)
            }
        }
    }
}

struct RegularVersionedFileDetail: View {
    let store: StoreOf<VersionedFilesFeature>
    let file: VersionedFile

    private var selectedCount: Int {
        store.selection[file.id]?.count ?? 0
    }

    var body: some View {
        FormGroup {
            FormRow {
                EmptyView()
            } control: {
                HStack(spacing: .space8) {
                    Button(
                        selectedCount == 0
                            ? L10n.VersionedFiles.deleteSelectedNone
                            : L10n.VersionedFiles.deleteVersions(selectedCount)
                    ) {
                        store.send(.deleteSelectedButtonTapped(fileID: file.id))
                    }
                    .buttonStyle(.ds(.secondary, size: .small))
                    .disabled(selectedCount == 0 || store.isWorking)
                    Button(L10n.VersionedFiles.deleteAll, role: .destructive) {
                        store.send(.deleteAllButtonTapped(fileID: file.id))
                    }
                    .buttonStyle(.ds(.secondary, size: .small))
                    .disabled(store.details[file.id] == nil || store.isWorking)
                }
                .fixedSize()
            }
            if let message = store.detailErrors[file.id] {
                FormRow {
                    DSNote(message, kind: .error)
                } control: {
                    EmptyView()
                }
            } else if let detail = store.details[file.id] {
                ForEach(detail.versions) { version in
                    versionRow(version)
                }
            } else {
                FormRow {
                    DSSpinner(size: .small)
                } control: {
                    EmptyView()
                }
            }
        }
    }

    private func versionRow(_ version: FileVersion) -> some View {
        FormRow {
            Toggle(
                isOn: store.selection[file.id]?.contains(version.id) ?? false,
                onToggle: { store.send(.versionToggled(fileID: file.id, versionID: version.id)) }
            ) {
                VStack(alignment: .leading, spacing: .space2) {
                    Text(ServerSettingsFormat.dateAndTime(version.capturedAt))
                    if let subtitle = VersionedFileWords.subtitle(version) {
                        Text(subtitle).type(.body3(.regular), style: .secondary)
                    }
                }
            }
            .toggleStyle(.regularCheckbox)
        } control: {
            Text(version.sizeLine)
                .foregroundStyle(Color.secondaryDS)
                .monospacedDigit()
        }
    }
}

#Preview("Files with history") {
    var state = VersionedFilesFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.page = PreviewVersions.page
    state.phase = .loaded
    state.expanded = ["f1"]
    state.details = ["f1": PreviewVersions.detail]
    return RegularVersionedFilesPane(store: Store(initialState: state) { EmptyReducer() })
        .previewCanvas(.settingsWindow)
        .background(Color.regularCard)
}

#Preview("Empty") {
    var state = VersionedFilesFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.page = VersionedFilesPage()
    state.phase = .loaded
    return RegularVersionedFilesPane(store: Store(initialState: state) { EmptyReducer() })
        .previewCanvas(.window)
        .background(Color.regularCard)
}
