import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import NXTFoundation

public extension EditShareFeature.State {
    var id: Share.ID {
        share.id
    }

    var accessMode: ShareAccessMode {
        accessChoice.accessMode
    }

    internal static let secondsPerDay: TimeInterval = .day

    var isExpiryEnabled: Bool {
        expiryPreset != .never
    }

    var isExpired: Bool {
        share.expiresAt.map { $0 <= openedAt } ?? false
    }

    var daysLeft: Int {
        max(0, Int((expiresAt.timeIntervalSince(openedAt) / Self.secondsPerDay).rounded(.up)))
    }

    internal var trimmedLabel: String {
        label.trimmed
    }

    internal var savedLabel: String? {
        share.trimmedLabel == nil && trimmedLabel == share.displayName ? nil : trimmedLabel
    }

    var hasChanges: Bool {
        let isExpiryChanged = isExpiryEnabled
            ? share.expiresAt != expiresAt
            : share.expiresAt != nil
        return isChangedApartFromExpiry || isExpiryChanged
    }

    var hasEdits: Bool {
        let isExpiryEdited = expiryPreset != openedExpiryPreset
            || (isExpiryEnabled && expiresAt != openedExpiresAt)
        return isChangedApartFromExpiry || isExpiryEdited
    }

    private var isChangedApartFromExpiry: Bool {
        let isPeopleChanged = target == .users && selectedUserIDs != Set(share.permittedUserIds ?? [])
        return savedLabel != share.trimmedLabel
            || accessMode != share.accessMode
            || permissions != share.permissions
            || target != share.sharingType
            || isPeopleChanged
            || isPasswordEnabled != share.hasPassword
            || !newPassword.isEmpty
    }

    var isLeavingGuarded: Bool {
        hasEdits || isSaving
    }

    internal var isPasswordMissing: Bool {
        isPasswordEnabled && !share.hasPassword && newPassword.isEmpty
    }

    internal var isSaveEnabled: Bool {
        guard !isSaving, hasChanges, !trimmedLabel.isEmpty else { return false }
        if target == .users {
            return !selectedUserIDs.isEmpty
        }
        return true
    }

    internal var selectedUsers: [User] {
        shareableUsers.filter { selectedUserIDs.contains($0.id) }
    }

    internal var passwordChange: UpdateShareRequest.PasswordChange {
        if target == .users {
            return share.hasPassword ? .remove : .keep
        }
        if isPasswordEnabled, !newPassword.isEmpty {
            return .set(newPassword)
        }
        if !isPasswordEnabled, share.hasPassword {
            return .remove
        }
        return .keep
    }
}
