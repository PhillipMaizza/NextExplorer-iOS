import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

private enum Metrics {
    static let width: CGFloat = 560
    static let browserHeight: CGFloat = 220
}

/// Assign or edit a user volume as a native sheet: a label, the access mode, and for a new
/// volume a folder browser on the server (click to choose, double click to open).
struct RegularVolumeAssignSheet: View {
    let store: StoreOf<UserManagementFeature>
    @Dependency(\.filesClient) private var filesClient

    @State private var listing: AdminDirectoryListing?
    @State private var browsePhase: DataPhase = .idle
    /// The folder being listed; `nil` is the server's volume root. A `.task(id:)` key, so
    /// opening folders quickly cancels the listing before the next.
    @State private var browsePath: String?
    @State private var browseAttempt = 0

    var body: some View {
        let sheet = store.volumeSheet
        let isEditing = sheet?.isEditing ?? false
        FormSheet(
            title: isEditing ? L10n.UserDetail.volumeSheetTitleEdit : L10n.UserDetail.volumeSheetTitleNew,
            confirmTitle: isEditing ? L10n.UserDetail.volumeSheetSaveEdit : L10n.UserDetail.volumeSheetSaveNew,
            isConfirmEnabled: sheet?.isSubmitEnabled ?? false,
            phase: FormSheetPhase(isWorking: sheet?.isSubmitting ?? false),
            errorMessage: sheet?.errorMessage ?? sheet?.labelError ?? sheet?.pathError,
            width: Metrics.width,
            onCancel: { store.send(.volumeSheetDismissed) },
            onConfirm: { store.send(.volumeSubmitTapped) }
        ) {
            FormSheetRow(L10n.UserDetail.volumeSheetLabelField) {
                DSTextField(L10n.UserDetail.volumeSheetLabelField, text: Binding(
                    get: { store.volumeSheet?.label ?? "" },
                    set: { store.send(.volumeLabelChanged($0)) }
                ), prompt: L10n.UserDetail.volumeSheetLabelPlaceholder)
                    .autocorrectionDisabled()
            }
            FormSheetRow(L10n.UserDetail.volumeSheetAccessMode) {
                DSSegmentedControl(
                    L10n.UserDetail.volumeSheetAccessMode,
                    options: ShareAccessMode.allCases,
                    selection: Binding(
                        get: { store.volumeSheet?.accessMode ?? .readwrite },
                        set: { store.send(.volumeAccessModeChanged($0)) }
                    )
                ) { $0.title }
            }
            FormSheetRow(L10n.UserDetail.volumeSheetDirectory) {
                if isEditing {
                    Text(sheet?.selectedPath ?? "")
                        .monospaced()
                        .foregroundStyle(Color.regularChromeSecondary)
                        .textSelection(.enabled)
                } else {
                    browser(selectedPath: sheet?.selectedPath ?? "")
                }
            }
        }
        .task(id: BrowseRequest(path: browsePath, attempt: browseAttempt)) {
            guard store.volumeSheet?.isEditing == false else { return }
            await loadDirectories(path: browsePath)
        }
    }

    private var browserHeader: some View {
        HStack(spacing: .space8) {
            Button { browsePath = listing?.parent } label: {
                IconKit.back.foregroundStyle(Color.regularChromeSecondary)
            }
            .buttonStyle(.plain)
            .disabled(listing?.parent == nil)
            .accessibilityLabelWithTooltip(L10n.UserDetail.directoryPickerGoUp)
            Text(listing?.current ?? "")
                .monospaced()
                .lineLimit(1)
                .truncationMode(.head)
            Spacer(minLength: .zero)
        }
        .regularListRow(isSelected: false)
    }

    private var browserFooter: some View {
        HStack {
            Spacer(minLength: .zero)
            if let current = listing?.current {
                Button(L10n.UserDetail.directoryPickerUseThis) { store.send(.volumePathSelected(current)) }
                    .buttonStyle(.regularDS(.secondary, size: .small))
            }
        }
        .padding(.vertical, .space8)
        .regularListRow(isSelected: false)
    }

    private func browser(selectedPath: String) -> some View {
        VStack(spacing: .zero) {
            browserHeader
            Hairline()
            ScrollView {
                LazyVStack(spacing: .zero) {
                    ForEach(listing?.directories ?? [], id: \.path) { directory in
                        directoryRow(directory, isSelected: directory.path == selectedPath)
                        #if os(iOS)
                            Hairline()
                        #endif
                    }
                    if let browseError = browsePhase.errorMessage {
                        DSNote(
                            browseError,
                            kind: .error,
                            actionTitle: L10n.Common.retry,
                            action: { browseAttempt += 1 }
                        )
                        .regularListRow(isSelected: false)
                        .regularDialogReveal()
                    }
                }
                .animation(DSMotion.stateFade, value: listing?.current)
                .animation(DSMotion.quickFade, value: selectedPath)
            }
            .frame(height: Metrics.browserHeight)
            .overlay {
                if browsePhase == .loading, listing == nil {
                    RegularSpinner()
                        .regularDialogReveal()
                }
            }
            Hairline()
            browserFooter
        }
        .regularListBox()
    }

    private func directoryRow(_ directory: AdminDirectory, isSelected: Bool) -> some View {
        HStack(spacing: .space8) {
            ItemIcon(kind: "", isDirectory: true)
            Text(directory.name).lineLimit(1)
            Spacer(minLength: .zero)
            IconKit.chevronRight
                .imageScale(.small)
                .foregroundStyle(Color.regularChromeSecondary)
        }
        .foregroundStyle(Color.regularChromeText)
        .regularListRow(isSelected: isSelected)
        #if os(iOS)
            .regularMinHeight(.xxLarge)
        #endif
            .regularSelectable(
                isSelected: isSelected,
                onSelect: { store.send(.volumePathSelected(directory.path)) },
                open: (L10n.UserDetail.directoryPickerOpen(directory.name), { browsePath = directory.path })
            )
    }

    private func loadDirectories(path: String?) async {
        browsePhase = .loading
        do {
            let next = try await filesClient.browseAdminDirectories(store.serverURL, path)
            guard !Task.isCancelled else { return }
            listing = next
            browsePhase = .loaded
        } catch {
            guard !Task.isCancelled else { return }
            let message = (error as? FilesClientError)?.userMessage
            browsePhase = .failed(message ?? L10n.UserDetail.directoryPickerFailed)
        }
    }
}

private struct BrowseRequest: Hashable {
    let path: String?
    let attempt: Int
}

@MainActor
private func volumeSheetPreview(editing volumeID: String? = nil, error: String? = nil) -> some View {
    var state = UserManagementFeature.State(
        serverURL: SampleServer.cloudURL,
        currentUserID: "u1"
    )
    var sheet = UserManagementFeature.VolumeSheetState(userID: "u2", editingVolumeID: volumeID)
    sheet.label = volumeID == nil ? "" : "Media"
    sheet.selectedPath = volumeID == nil ? "" : "/mnt/media"
    sheet.errorMessage = error
    state.volumeSheet = sheet
    return RegularVolumeAssignSheet(store: Store(initialState: state) { UserManagementFeature() })
        .dependency(\.filesClient, .previewValue)
}

#Preview("Assign") {
    volumeSheetPreview()
}

#Preview("Edit") {
    volumeSheetPreview(editing: "v1")
}

#Preview("Error") {
    volumeSheetPreview(editing: "v1", error: "The folder no longer exists.")
}
