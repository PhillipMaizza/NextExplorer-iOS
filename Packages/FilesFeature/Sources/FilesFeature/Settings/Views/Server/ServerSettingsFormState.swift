import CoreModels
import SwiftUI

protocol ServerSettingsFormState {
    var isUnavailable: Bool { get }
    var phase: SettingsFormPhase { get }
    var errorMessage: String? { get }
    var isSaving: Bool { get }
    var hasLoaded: Bool { get }
}

extension ServerSettingsPage {
    init(
        title: String,
        subtitle: String,
        unavailableMessage: String,
        form: some ServerSettingsFormState,
        onAppear: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            unavailableMessage: unavailableMessage,
            isUnavailable: form.isUnavailable,
            failureMessage: form.phase.errorMessage,
            errorMessage: form.errorMessage,
            isLoadingFirstTime: form.phase == .loading && !form.hasLoaded && !form.isUnavailable,
            isBusy: form.isSaving,
            onAppear: onAppear,
            content: content
        )
    }
}
