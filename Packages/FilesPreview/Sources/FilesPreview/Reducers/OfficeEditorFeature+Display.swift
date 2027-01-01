import Localization

extension OfficeEditorFeature.SaveState {
    var title: String {
        switch self {
        case .saved: L10n.OfficeEditor.saved
        case .saving: L10n.OfficeEditor.saving
        case .failed: L10n.Common.saveFailedTitle
        }
    }
}

extension OfficeEditorFeature.State {
    var statusSubtitle: String? {
        guard launch != nil else { return nil }
        return isClosing
            ? OfficeEditorFeature.SaveState.saving.title
            : isViewOnly ? L10n.OfficeEditor.viewOnly : saveState.title
    }
}
