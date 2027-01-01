public struct UserActionFailure: Equatable {
    public let title: String
    public let reason: String
    public let retry: UserDetailFeature.Action?
}

extension UserDetailFeature.State {
    var actionFailure: UserActionFailure? {
        failure.map {
            UserActionFailure(
                title: title(for: $0),
                reason: $0.message,
                retry: $0.operation == .savingProfile && isProfileSaveEnabled ? .saveProfileButtonTapped : nil
            )
        }
    }
}

public extension UserManagementFeature.State {
    var actionFailure: UserActionFailure? {
        detail?.actionFailure
    }
}
