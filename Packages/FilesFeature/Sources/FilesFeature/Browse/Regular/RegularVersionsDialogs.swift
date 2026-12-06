import CoreModels
import DesignSystem
import FolderPickerFeature
import Localization
import SwiftUI

struct RegularVersionsDialogs: ViewModifier {
    @Bindable var model: VersionsModel

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: model.isPresented(\.versionToRestore)) { restoreDialog }
            .sheet(isPresented: model.isPresented(\.versionToRename)) { renameSheet }
            .sheet(isPresented: model.isPresented(\.versionToDelete)) { deleteDialog }
            .sheet(isPresented: model.isPresented(\.replacePicker)) {
                if let store = model.replacePicker {
                    DestinationPickerView(store: store)
                }
            }
            .sheet(isPresented: model.isPresented(\.replacement)) { replaceDialog }
            .sheet(item: $model.textPreview) { preview in
                VersionTextSheet(preview: preview)
            }
            .sheet(isPresented: $model.isConfirmingDeleteAll) {
                AlertDialog(
                    icon: .delete,
                    title: L10n.FileInfo.deleteAllTitle,
                    message: L10n.FileInfo.deleteMessage,
                    confirmTitle: L10n.Common.delete,
                    onConfirm: { model.deleteAllConfirmed() },
                    onCancel: { model.isConfirmingDeleteAll = false }
                )
            }
    }

    private var restoreDialog: some View {
        let version = model.versionToRestore
        return AlertDialog(
            icon: .restore,
            title: L10n.FileInfo.restoreTitle,
            message: version.map { L10n.FileInfo.restoreMessage(VersionsModel.date($0.modifiedAt)) },
            confirmTitle: L10n.FileInfo.restoreConfirm,
            isDestructive: false,
            onConfirm: {
                if let version {
                    _ = model.restoreConfirmed(version)
                }
            },
            onCancel: { model.versionToRestore = nil }
        )
    }

    private var renameSheet: some View {
        let version = model.versionToRename
        return FormSheet(
            title: L10n.FileInfo.renameTitle,
            confirmTitle: L10n.Common.save,
            onCancel: { model.versionToRename = nil },
            onConfirm: {
                if let version {
                    model.renameConfirmed(version)
                }
            }
        ) {
            RegularTextField(
                L10n.FileInfo.renamePlaceholder,
                text: Binding(
                    get: { model.renameDraft },
                    set: { model.renameDraft = FileVersion.cappedLabel($0) }
                ),
                prompt: L10n.FileInfo.renamePlaceholder
            )
            .onSubmit {
                if let version {
                    model.renameConfirmed(version)
                }
            }
        }
    }

    private var deleteDialog: some View {
        let version = model.versionToDelete
        return AlertDialog(
            icon: .delete,
            title: L10n.FileInfo.deleteTitle,
            message: L10n.FileInfo.deleteMessage,
            confirmTitle: L10n.Common.delete,
            onConfirm: {
                if let version {
                    model.deleteConfirmed(version)
                }
            },
            onCancel: { model.versionToDelete = nil }
        )
    }

    private var replaceDialog: some View {
        let replacement = model.replacement
        return AlertDialog(
            icon: .warning,
            title: L10n.FileInfo.replaceTitle,
            message: replacement.map {
                L10n.FileInfo.replaceMessage(
                    ($0.targetPath as NSString).lastPathComponent,
                    VersionsModel.date($0.version.modifiedAt)
                )
            },
            confirmTitle: L10n.Browse.transferConflictReplace,
            onConfirm: {
                if let replacement {
                    _ = model.replaceConfirmed(replacement)
                }
            },
            onCancel: { model.replacement = nil }
        )
    }
}

#Preview("Delete all confirmation") {
    let model = VersionsModel()
    model.isConfirmingDeleteAll = true
    return Text(verbatim: SampleName.reportPDF)
        .previewCanvas(.inspector)
        .modifier(RegularVersionsDialogs(model: model))
}
