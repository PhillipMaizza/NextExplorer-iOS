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
            thumbnailSettings?.form.failure,
            canRetry: thumbnailSettings?.isSaveEnabled,
            .thumbnailSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            uploadSettings?.form.failure,
            canRetry: uploadSettings?.isSaveEnabled,
            .uploadSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            ffmpegSettings?.form.failure,
            canRetry: ffmpegSettings?.isSaveEnabled,
            .ffmpegSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            trashSettings?.failure,
            canRetry: trashSettings?.isSaveEnabled,
            .trashSettings(.presented(.saveButtonTapped))
        )
    }

    private var serverFailure: AdminSaveFailure? {
        failure(
            searchIndexSettings?.failure,
            canRetry: searchIndexSettings?.isSaveEnabled,
            .searchIndexSettings(.presented(.saveButtonTapped))
        ) ?? failure(
            folderSizeSettings?.failure,
            canRetry: folderSizeSettings?.isSaveEnabled,
            .folderSizeSettings(.presented(.saveButtonTapped))
        )
    }

    private var accountFailure: AdminSaveFailure? {
        failure(
            serverDetails?.errorMessage.map(SettingsFailure.save),
            canRetry: serverDetails?.isSaveEnabled,
            .serverDetails(.presented(.updateButtonTapped))
        ) ?? failure(
            accessRules?.failure,
            canRetry: accessRules?.isSaveEnabled,
            .accessRules(.presented(.saveButtonTapped))
        ) ?? failure(
            activityLog?.phase == .loaded ? activityLog?.settingsError.map(SettingsFailure.save) : nil,
            canRetry: activityLog?.isSaveSettingsEnabled,
            .activityLog(.presented(.saveSettingsButtonTapped))
        )
    }

    private func failure(
        _ failure: SettingsFailure?,
        canRetry: Bool?,
        _ retry: AdminSettingsFeature.Action
    ) -> AdminSaveFailure? {
        switch failure {
        case let .save(message): AdminSaveFailure(message: message, retry: canRetry == true ? retry : nil)
        case let .load(message): AdminSaveFailure(message: message, retry: nil)
        case nil: nil
        }
    }
}
