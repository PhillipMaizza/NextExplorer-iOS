import ComposableArchitecture
import CoreModels
import DesignSystem
import FolderPickerFeature
import Localization
import SwiftUI

struct RegularVersionsDialogs: ViewModifier {
    @Bindable var store: StoreOf<VersionsFeature>

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: store.isPresenting(.restore)) { restoreDialog }
            .sheet(isPresented: store.isPresenting(.rename)) { renameSheet }
            .sheet(isPresented: store.isPresenting(.delete)) { deleteDialog }
            .sheet(item: $store.scope(state: \.replacePicker, action: \.replacePicker)) { pickerStore in
                DestinationPickerView(store: pickerStore)
            }
            .sheet(isPresented: store.isPresenting(.replace)) { replaceDialog }
            .sheet(item: store.presented(.text, \.textPreview)) { preview in
                VersionTextSheet(preview: preview)
            }
            .sheet(isPresented: store.isPresenting(.deleteAll)) {
                AlertDialog(
                    icon: .delete,
                    title: L10n.FileInfo.deleteAllTitle,
                    message: L10n.FileInfo.deleteMessage,
                    confirmTitle: L10n.Common.delete,
                    cancelTitle: L10n.Dialog.keepVersions,
                    onConfirm: { store.send(.deleteAllConfirmed) },
                    onCancel: { store.send(.dialogDismissed(.deleteAll)) }
                )
            }
    }

    private var restoreDialog: some View {
        let version = store.versionToRestore
        return AlertDialog(
            icon: .restore,
            title: L10n.FileInfo.restoreTitle,
            message: version.map { L10n.FileInfo.restoreMessage(VersionFormat.date($0.modifiedAt)) },
            confirmTitle: L10n.FileInfo.restoreConfirm,
            cancelTitle: L10n.Dialog.keepCurrent,
            isDestructive: false,
            onConfirm: {
                if let version {
                    store.send(.restoreConfirmed(version))
                }
            },
            onCancel: { store.send(.dialogDismissed(.restore)) }
        )
    }

    private var renameSheet: some View {
        let version = store.versionToRename
        return FormSheet(
            title: L10n.FileInfo.renameTitle,
            confirmTitle: L10n.Common.save,
            onCancel: { store.send(.dialogDismissed(.rename)) },
            onConfirm: {
                if let version {
                    store.send(.renameConfirmed(version, label: store.renameDraft))
                }
            }
        ) {
            DSTextField(
                L10n.FileInfo.renamePlaceholder,
                text: Binding(
                    get: { store.renameDraft },
                    set: { store.send(.renameDraftChanged($0)) }
                ),
                prompt: L10n.FileInfo.renamePlaceholder
            )
            .onSubmit {
                if let version {
                    store.send(.renameConfirmed(version, label: store.renameDraft))
                }
            }
        }
    }

    private var deleteDialog: some View {
        let version = store.versionToDelete
        return AlertDialog(
            icon: .delete,
            title: L10n.FileInfo.deleteTitle,
            message: L10n.FileInfo.deleteMessage,
            confirmTitle: L10n.Common.delete,
            cancelTitle: L10n.Dialog.keepVersion,
            onConfirm: {
                if let version {
                    store.send(.deleteConfirmed(version))
                }
            },
            onCancel: { store.send(.dialogDismissed(.delete)) }
        )
    }

    private var replaceDialog: some View {
        let replacement = store.replacement
        return AlertDialog(
            icon: .warning,
            title: L10n.FileInfo.replaceTitle,
            message: replacement.map {
                L10n.FileInfo.replaceMessage(
                    ($0.targetPath as NSString).lastPathComponent,
                    VersionFormat.date($0.version.modifiedAt)
                )
            },
            confirmTitle: L10n.Browse.transferConflictReplace,
            cancelTitle: L10n.Dialog.keepFile,
            onConfirm: {
                if let replacement {
                    store.send(.replaceConfirmed(replacement))
                }
            },
            onCancel: { store.send(.dialogDismissed(.replace)) }
        )
    }
}

#Preview("Delete all confirmation") {
    var state = VersionsFeature.State()
    state.dialog = .deleteAll([])
    return Text(verbatim: SampleName.reportPDF)
        .previewCanvas(.inspector)
        .modifier(RegularVersionsDialogs(store: Store(initialState: state) { VersionsFeature() }))
}
