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
            #if os(macOS)
                RegularVersionedFilesSearch(store: store)
            #endif
            RegularVersionedFilesTable(store: store)
            if let failure = store.listFailure {
                DSNote(failure.message, kind: .error)
            }
            pager
        }
        .versionedFilesDeleteAlert(store)
    }

    @ViewBuilder
    private var summary: some View {
        if let page = store.page ?? (store.phase == .loading ? VersionedFilesPage() : nil) {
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
            .opacity(store.page == nil ? 0 : 1)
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
