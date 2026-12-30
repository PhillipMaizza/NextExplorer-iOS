import ComposableArchitecture

public struct AdminSaveFailure: Equatable {
    public let message: String
    public let retry: AdminSettingsFeature.Action?
}

extension AdminSettingsFeature.State {
    public var saveFailure: AdminSaveFailure? {
        failedSave.flatMap { $0.message == dismissedSaveError ? nil : $0 }
    }

    var failedSave: AdminSaveFailure? {
        contentFailure ?? serverFailure ?? accountFailure
    }

    private var contentFailure: AdminSaveFailure? {
        failure(
            thumbnailSettings?.form.errorMessage,
            canRetry: thumbnailSettings?.isSaveEnabled,
            .thumbnailSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            uploadSettings?.form.errorMessage,
            canRetry: uploadSettings?.isSaveEnabled,
            .uploadSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            ffmpegSettings?.form.errorMessage,
            canRetry: ffmpegSettings?.isSaveEnabled,
            .ffmpegSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            trashSettings?.errorMessage,
            canRetry: trashSettings?.isSaveEnabled,
            .trashSettings(.presented(.saveButtonTapped))
        )
    }

    private var serverFailure: AdminSaveFailure? {
        failure(
            searchIndexSettings?.errorMessage,
            canRetry: searchIndexSettings?.isSaveEnabled,
            .searchIndexSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            folderSizeSettings?.errorMessage,
            canRetry: folderSizeSettings?.isSaveEnabled,
            .folderSizeSettings(.presented(.saveButtonTapped))
        )
    }

    private var accountFailure: AdminSaveFailure? {
        failure(
            serverDetails?.errorMessage,
            canRetry: serverDetails?.isSaveEnabled,
            .serverDetails(.presented(.updateButtonTapped))
        ) ?? failure(
            accessRules?.errorMessage,
            canRetry: accessRules?.isSaveEnabled,
            .accessRules(.presented(.saveButtonTapped))
        ) ?? failure(
            activityLog?.phase.errorMessage == nil ? activityLog?.settingsError : nil,
            canRetry: activityLog?.isSaveSettingsEnabled,
            .activityLog(.presented(.saveSettingsButtonTapped))
        )
    }

    private func failure(
        _ message: String?,
        canRetry: Bool?,
        _ retry: AdminSettingsFeature.Action
    ) -> AdminSaveFailure? {
        message.map { AdminSaveFailure(message: $0, retry: canRetry == true ? retry : nil) }
    }
}
