import CoreModels
import SwiftUI

public protocol ServerSettingsFormState {
    var phase: SettingsFormPhase { get }
    var errorMessage: String? { get }
    var hasLoaded: Bool { get }
}

public extension ServerSettingsFormState {
    var isSaving: Bool {
        phase.isSaving
    }

    var isUnavailable: Bool {
        phase.isUnavailable
    }

    var showsForm: Bool {
        !isUnavailable && phase.errorMessage == nil
    }

    var isLoadingFirstTime: Bool {
        phase == .loading && !hasLoaded && !isUnavailable
    }
}

extension ServerSettingsPage {
    init(
        title: String,
        subtitle: String,
        unavailableMessage: String,
        form: some ServerSettingsFormState,
        showsErrorInInfo: Bool = false,
        onRetry: (() -> Void)? = nil,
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
            showsErrorInInfo: showsErrorInInfo,
            isLoadingFirstTime: form.isLoadingFirstTime,
            isBusy: form.isSaving,
            onRetry: onRetry,
            onAppear: onAppear,
            content: content
        )
    }
}
