import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Foundation
import Localization
import SwiftUI

extension UserSecurityReset {
    /// Toast shown once the server has applied the reset.
    var toast: String {
        switch self {
        case .lock: L10n.UserManagement.toastUnlocked
        case .twoFactor: L10n.UserManagement.toastTwoFactorReset
        case .passkeys: L10n.UserManagement.toastPasskeysRemoved
        }
    }

    var actionTitle: String {
        switch self {
        case .lock: L10n.UserDetail.lockRelease
        case .twoFactor: L10n.UserDetail.twoFactorReset
        case .passkeys: L10n.UserDetail.passkeysRemove
        }
    }

    var buttonRole: ButtonRole? {
        switch self {
        case .passkeys: .destructive
        case .lock, .twoFactor: nil
        }
    }

    var alertIcon: DSAlertIcon {
        switch self {
        case .passkeys: .delete
        case .lock, .twoFactor: .lock
        }
    }

    /// Confirmation title; a lock release never asks, so it has none.
    var confirmTitle: String? {
        switch self {
        case .lock: nil
        case .twoFactor: L10n.UserDetail.resetTwoFactorTitle
        case .passkeys: L10n.UserDetail.resetPasskeysTitle
        }
    }

    var keepTitle: String? {
        switch self {
        case .lock: nil
        case .twoFactor: L10n.Dialog.keepTwoFactor
        case .passkeys: L10n.Dialog.keepPasskeys
        }
    }

    func confirmMessage(for name: String) -> String? {
        switch self {
        case .lock: nil
        case .twoFactor: L10n.UserDetail.resetTwoFactorMessage(name)
        case .passkeys: L10n.UserDetail.resetPasskeysMessage(name)
        }
    }
}

/// One account recovery row of the user detail, shared by the iOS Security tab and the Mac form.
/// A lock and a second factor only appear while there is something to reset; the server does not
/// say who has passkeys, so that row is always there.
struct UserRecoveryRow: Identifiable {
    let reset: UserSecurityReset
    let icon: Image
    let title: String
    let subtitle: String

    var id: UserSecurityReset {
        reset
    }

    static func rows(for user: User) -> [UserRecoveryRow] {
        var rows: [UserRecoveryRow] = []
        if let until = user.lockedUntil {
            rows.append(UserRecoveryRow(
                reset: .lock,
                icon: IconKit.lock,
                title: L10n.UserDetail.lockTitle,
                subtitle: L10n.UserDetail.lockedUntil(until.formatted(date: .abbreviated, time: .shortened))
            ))
        }
        if user.isTwoFactorEnabled {
            rows.append(UserRecoveryRow(
                reset: .twoFactor,
                icon: IconKit.twoFactor,
                title: L10n.UserDetail.twoFactorTitle,
                subtitle: L10n.UserDetail.twoFactorOn
            ))
        }
        rows.append(UserRecoveryRow(
            reset: .passkeys,
            icon: IconKit.singleSignOn,
            title: L10n.UserDetail.passkeysTitle,
            subtitle: L10n.UserDetail.passkeysSubtitle
        ))
        return rows
    }
}

/// The confirmation for a two factor or passkey reset. Releasing a lock never presents it.
@MainActor
func removeVolumeAlert(store: StoreOf<UserVolumesFeature>) -> DSAlertSheet {
    DSAlertSheet(
        icon: .drive,
        title: L10n.UserDetail.removeVolumeTitle,
        message: store.volumeToRemove.map { L10n.UserDetail.removeVolumeMessage($0.label) },
        confirmTitle: L10n.Common.remove,
        dismissTitle: L10n.Dialog.keepVolume,
        role: .destructive,
        onConfirm: { store.send(.removeVolumeConfirmed) },
        onDismiss: { store.send(.removeVolumeCancelled) }
    )
}

@MainActor
func grantAdminAlert(store: StoreOf<UserDetailFeature>) -> DSAlertSheet {
    DSAlertSheet(
        icon: .shield,
        title: L10n.UserDetail.grantAdminTitle,
        message: store.confirmation?.grantAdmin.map { L10n.UserDetail.grantAdminMessage($0.displayLabel) },
        confirmTitle: L10n.UserDetail.roleGrantAdmin,
        dismissTitle: L10n.Dialog.keepAsMember,
        role: .standard,
        onConfirm: { store.send(.grantAdminConfirmed) },
        onDismiss: { store.send(.grantAdminCancelled) }
    )
}

@MainActor
func removeUserAlert(store: StoreOf<UserDetailFeature>) -> DSAlertSheet {
    DSAlertSheet(
        icon: .delete,
        title: L10n.UserDetail.removeUserTitle,
        message: store.confirmation?.delete.map { L10n.UserDetail.removeUserMessage($0.displayLabel) },
        confirmTitle: L10n.Common.remove,
        dismissTitle: L10n.Dialog.keepUser,
        role: .destructive,
        onConfirm: { store.send(.deleteUserConfirmed) },
        onDismiss: { store.send(.deleteUserCancelled) }
    )
}

@MainActor
func securityResetAlert(store: StoreOf<UserDetailFeature>) -> DSAlertSheet {
    let reset = store.confirmation?.securityReset
    return DSAlertSheet(
        icon: reset?.alertIcon ?? .lock,
        title: reset?.confirmTitle ?? "",
        message: reset.flatMap { $0.confirmMessage(for: store.user.displayLabel) },
        confirmTitle: reset?.actionTitle ?? "",
        dismissTitle: reset?.keepTitle,
        role: .destructive,
        onConfirm: { store.send(.securityResetConfirmed) },
        onDismiss: { store.send(.securityResetCancelled) }
    )
}
