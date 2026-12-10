import ComposableArchitecture
import CoreModels
import FolderPickerFeature

extension VersionsModel {
    var versionToRestore: FileVersion? {
        get {
            if case let .restore(version, _) = dialog {
                version
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .restore($0, target: nil) }, where: { $0.isRestore }) }
    }

    var restoreTarget: FileItem? {
        if case let .restore(_, target) = dialog {
            target
        } else {
            nil
        }
    }

    var versionToDelete: FileVersion? {
        get {
            if case let .delete(version) = dialog {
                version
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .delete($0) }, where: { $0.isDelete }) }
    }

    var versionToRename: FileVersion? {
        get {
            if case let .rename(version, _) = dialog {
                version
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .rename($0, draft: $0.label ?? "") }, where: { $0.isRename }) }
    }

    var renameDraft: String {
        get {
            if case let .rename(_, draft) = dialog {
                draft
            } else {
                ""
            }
        }
        set {
            if case let .rename(version, _) = dialog {
                dialog = .rename(version, draft: newValue)
            }
        }
    }

    var textPreview: VersionTextPreview? {
        get {
            if case let .text(preview) = dialog {
                preview
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .text($0) }, where: { $0.isText }) }
    }

    var replacePicker: StoreOf<DestinationPickerFeature>? {
        get {
            if case let .picking(store) = dialog {
                store
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .picking($0) }, where: { $0.isPicking }) }
    }

    var replacement: VersionReplacement? {
        get {
            if case let .replace(replacement) = dialog {
                replacement
            } else {
                nil
            }
        }
        set { dialog = replacing(newValue, in: { .replace($0) }, where: { $0.isReplace }) }
    }

    var isConfirmingDeleteAll: Bool {
        get { dialog == .deleteAll }
        set { dialog = replacing(newValue ? true : nil, in: { _ in .deleteAll }, where: { $0 == .deleteAll }) }
    }

    private func replacing<Value>(
        _ value: Value?,
        in make: (Value) -> VersionsDialog,
        where isCurrent: (VersionsDialog) -> Bool
    ) -> VersionsDialog? {
        if let value {
            return make(value)
        }
        guard let dialog, isCurrent(dialog) else { return dialog }
        return nil
    }
}
