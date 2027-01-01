import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import FolderPickerFeature
import Localization
import SwiftUI

private enum Metrics {
    static let width: CGFloat = .dialogWidthLarge
}

/// Assign or edit a user volume as a native sheet: a label, the access mode, and for a new
/// volume the folder on the server, chosen in the shared folder picker.
struct RegularVolumeAssignSheet: View {
    @Bindable var store: StoreOf<UserVolumesFeature>

    var body: some View {
        let sheet = store.sheet
        let isEditing = sheet?.isEditing ?? false
        FormSheet(
            title: isEditing ? L10n.UserDetail.volumeSheetTitleEdit : L10n.UserDetail.volumeSheetTitleNew,
            confirmTitle: isEditing ? L10n.EditShare.save : L10n.UserDetail.volumeSheetSaveNew,
            isConfirmEnabled: store.isVolumeSaveEnabled,
            phase: FormSheetPhase(isWorking: sheet?.isSubmitting ?? false),
            errorMessage: sheet?.errorMessage ?? sheet?.labelError ?? sheet?.pathError,
            width: Metrics.width,
            onCancel: { store.send(.volumeSheetDismissed) },
            onConfirm: { store.send(.volumeSubmitButtonTapped) }
        ) {
            FormSheetRow(L10n.UserDetail.volumeSheetLabelField) {
                DSTextField(
                    L10n.UserDetail.volumeSheetLabelField,
                    text: $store.volumeLabel,
                    prompt: L10n.UserDetail.volumeSheetLabelPlaceholder
                )
                .autocorrectionDisabled()
            }
            FormSheetRow(L10n.UserDetail.volumeSheetAccessMode) {
                DSSegmentedControl(
                    L10n.UserDetail.volumeSheetAccessMode,
                    options: ShareAccessMode.allCases,
                    selection: $store.volumeAccessMode,
                    isFullWidth: true
                ) { $0.title }
            }
            FormSheetRow(L10n.UserDetail.volumeSheetDirectory) {
                folderRow(path: sheet?.selectedPath ?? "", isEditing: isEditing)
            }
        }
        .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) {
            DestinationPickerView(store: $0)
        }
    }

    private func folderRow(path: String, isEditing: Bool) -> some View {
        HStack(spacing: .space12) {
            ItemTile(name: "", isDirectory: true)
            Text(path.isEmpty ? L10n.Uploads.reviewChooseFolder : path)
                .type(.body2(.regular), style: path.isEmpty ? .secondary : .primaryOnSurface)
                .lineLimit(1)
                .truncationMode(.head)
                .textSelection(.enabled)
            Spacer(minLength: .zero)
            if !isEditing {
                Button(L10n.MacSettings.choose) { store.send(.volumeFolderButtonTapped) }
                    .buttonStyle(.ds(.secondary, size: .small))
            }
        }
        .padding(.space12)
        .regularGroupedRows()
    }
}

@MainActor
private func volumeSheetPreview(editing volumeID: String? = nil, error: String? = nil) -> some View {
    var state = previewDetailState(userID: "u2")
    var sheet = UserVolumesFeature.VolumeSheetState(userID: "u2", editingVolumeID: volumeID)
    sheet.label = volumeID == nil ? "" : "Media"
    sheet.selectedPath = volumeID == nil ? "" : "/mnt/media"
    sheet.phase = error.map { .failed($0) } ?? .idle
    state.volumes.sheet = sheet
    return RegularVolumeAssignSheet(store: Store(initialState: state.volumes) { UserVolumesFeature() })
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
