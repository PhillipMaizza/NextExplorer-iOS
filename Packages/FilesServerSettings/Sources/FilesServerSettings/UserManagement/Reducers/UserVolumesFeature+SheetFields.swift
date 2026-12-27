import CoreModels

extension UserVolumesFeature.State {
    var isVolumeSaveEnabled: Bool {
        sheet?.isSubmitEnabled == true && isSheetDirty
    }

    var isSheetDirty: Bool {
        guard let sheet else { return false }
        guard let volume = volumes.first(where: { $0.id == sheet.editingVolumeID }) else {
            return !sheet.label.isEmpty || !sheet.selectedPath.isEmpty || sheet.accessMode != .readwrite
        }
        return sheet.label != volume.label || sheet.accessMode != volume.accessMode
    }

    var volumeLabel: String {
        get { sheet?.label ?? "" }
        set { sheet?.label = newValue }
    }

    var volumeAccessMode: ShareAccessMode {
        get { sheet?.accessMode ?? .readwrite }
        set { sheet?.accessMode = newValue }
    }
}
