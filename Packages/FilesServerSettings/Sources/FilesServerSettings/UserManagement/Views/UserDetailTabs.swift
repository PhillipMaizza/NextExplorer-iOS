import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private typealias Metrics = UserDetailMetrics

// MARK: Profile tab

/// General info form + roles card, plus the Danger Zone (remove user) unless the admin is
/// viewing their own account.
struct ProfileTabView: View {
    @Bindable var store: StoreOf<UserDetailFeature>
    let user: User

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            Card(L10n.UserDetail.sectionGeneralInfo) {
                LabeledField(L10n.UserDetail.profileDisplayNameField) {
                    DSTextField(
                        L10n.UserDetail.profileDisplayNamePlaceholder,
                        text: $store.editDisplayName
                    )
                    .autocorrectionDisabled()
                    .onSubmit { store.send(.saveProfileButtonTapped) }
                }
                LabeledField(L10n.UserDetail.profileUsernameField) {
                    DSTextField(
                        L10n.UserDetail.profileUsernamePlaceholder,
                        text: $store.editUsername,
                        error: store.isProfileDirty ? store.profileUsernameError : nil
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { store.send(.saveProfileButtonTapped) }
                }
                LabeledField(L10n.UserDetail.profileEmailField) {
                    DSTextField(
                        L10n.UserDetail.profileEmailField,
                        text: $store.editEmail,
                        prompt: L10n.Common.emailPlaceholder,
                        error: store.isProfileDirty ? store.profileEmailError : nil
                    )
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { store.send(.saveProfileButtonTapped) }
                }
            }
            .disabled(store.isSavingProfile)

            Card(L10n.UserDetail.sectionRoles) {
                HStack(alignment: .top, spacing: .space8) {
                    (user.isAdmin ? IconKit.shield : IconKit.person)
                        .resizable().scaledToFit()
                        .foregroundStyle(user.isAdmin ? Color.accent : Color.secondaryDS)
                        .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                        .padding(.top, .space2)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(user.isAdmin ? L10n.UserDetail.roleAdmin : L10n.UserDetail.roleMember)
                            .type(.body2(.semibold), style: .primaryOnSurface)
                        Text(user.isAdmin ? L10n.UserDetail.roleAdminSubtitle : L10n.UserDetail.roleMemberSubtitle)
                            .type(.body3(.regular), style: .secondary)
                    }
                    Spacer(minLength: .space8)
                }
                failureNote(.updatingRoles)
                if store.isUpdatingRoles {
                    DSSpinner().frame(maxWidth: .infinity, alignment: .leading)
                } else if user.isAdmin {
                    // No "Revoke Admin": the backend refuses to demote any administrator
                    // (`PATCH /api/users/:id` 400s with "Demotion of admin is not allowed."), so
                    // offering the action would only ever produce an error.
                    DSNote(L10n.UserDetail.roleAdminLocked, kind: .info)
                } else {
                    Button(L10n.UserDetail.roleGrantAdmin) { store.send(.grantAdminButtonTapped) }
                        .buttonStyle(.ds(.secondary, width: .full))
                }
            }

            if !store.isOwnAccount {
                dangerZone
            }
        }
    }

    @ViewBuilder
    private func failureNote(_ operation: UserDetailFeature.Operation) -> some View {
        if let failure = store.state.failure(of: operation) {
            DSNote(failure.message, kind: .error, title: store.state.title(for: failure))
        }
    }

    private var dangerZone: some View {
        VStack(alignment: .leading, spacing: Metrics.cardSpacing) {
            Text(L10n.UserDetail.dangerZoneTitle).type(.body2(.semibold), style: .primaryOnSurface)
            Text(L10n.UserDetail.dangerZoneSubtitle)
                .type(.body3(.regular), style: .secondary)
            failureNote(.removingUser)
            Button {
                store.send(.deleteUserButtonTapped(user))
            } label: {
                DSButtonLabel(L10n.UserDetail.dangerZoneRemoveUser, icon: IconKit.delete)
            }
            .buttonStyle(.ds(.failure, width: .full, isLoading: store.isRemovingUser))
        }
        .padding(Metrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardCornerRadius)
                .fill(Color.negative.opacity(Metrics.dangerFillOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardCornerRadius)
                .strokeBorder(Color.negative.opacity(Metrics.dangerBorderOpacity), lineWidth: .borderWidthHairline)
        )
    }
}

// MARK: Security tab

/// Local password state (set/reset) and the linked SSO providers, both read only summaries
/// with a single action.
struct SecurityTabView: View {
    let store: StoreOf<UserDetailFeature>
    let user: User

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            Card(L10n.UserDetail.sectionLocalPassword) {
                HStack(alignment: .top, spacing: .space8) {
                    IconKit.lock
                        .resizable().scaledToFit()
                        .foregroundStyle(Color.secondaryDS)
                        .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                        .padding(.top, .space2)
                        .accessibilityHidden(true)
                    Text(
                        user.hasLocalPassword
                            ? L10n.UserDetail.passwordHasLocal
                            : L10n.UserDetail.passwordSSOOnly
                    )
                    .type(.body3(.regular), style: .secondary)
                    Spacer(minLength: .space8)
                }
                Button(user.hasLocalPassword ? L10n.UserDetail.passwordReset : L10n.UserDetail.passwordSet) {
                    store.send(.setPasswordButtonTapped)
                }
                .buttonStyle(.ds(.secondary, width: .full))
            }

            if !store.isOwnAccount {
                Card(L10n.UserDetail.sectionAccountRecovery) {
                    if let failure = store.state.failure(of: .resettingSecurity) {
                        DSNote(failure.message, kind: .error, title: store.state.title(for: failure))
                    }
                    VStack(alignment: .leading, spacing: .space24) {
                        ForEach(UserRecoveryRow.rows(for: user)) { row in
                            VStack(alignment: .leading, spacing: .space8) {
                                HStack(alignment: .top, spacing: .space8) {
                                    row.icon
                                        .resizable().scaledToFit()
                                        .foregroundStyle(Color.secondaryDS)
                                        .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                                        .padding(.top, .space2)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: .space2) {
                                        Text(row.title).type(.body2(.semibold), style: .primaryOnSurface)
                                        Text(row.subtitle).type(.body3(.regular), style: .secondary)
                                    }
                                    Spacer(minLength: .space8)
                                }
                                Button(row.reset.actionTitle, role: row.reset.buttonRole) {
                                    store.send(.securityResetButtonTapped(row.reset))
                                }
                                .buttonStyle(.ds(.secondary, width: .full))
                                .disabled(store.isResettingSecurity)
                            }
                        }
                    }
                }
            }

            Card(L10n.UserDetail.sectionSSO) {
                if user.oidcMethods.isEmpty {
                    HStack(spacing: .space8) {
                        IconKit.web
                            .resizable().scaledToFit()
                            .foregroundStyle(Color.tertiaryText)
                            .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                            .accessibilityHidden(true)
                        Text(L10n.UserDetail.ssoNone).type(.body3(.regular), style: .secondary)
                    }
                } else {
                    ForEach(Array(user.oidcMethods.enumerated()), id: \.offset) { index, method in
                        if index > 0 {
                            Divider().padding(.vertical, .space4)
                        }
                        HStack(spacing: .space8) {
                            IconKit.web
                                .resizable().scaledToFit()
                                .foregroundStyle(Color.secondaryDS)
                                .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                                .accessibilityHidden(true)
                            Text(method.provider ?? L10n.UserDetail.ssoBadge).type(
                                .body2(.regular),
                                style: .primaryOnSurface
                            )
                            Spacer()
                            DSChip(text: L10n.UserDetail.ssoLinked, tone: .green, size: .small)
                        }
                    }
                }
            }
        }
    }
}

// MARK: Volumes tab

/// Assigned volumes list (edit / remove each) plus the assign action, gated behind the
/// `USER_VOLUMES` server feature by the parent.
struct VolumesTabView: View {
    let store: StoreOf<UserVolumesFeature>

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            Card(L10n.UserDetail.sectionAssignedVolumes) {
                if store.phase == .loading {
                    ForEach(ServerSettingsPlaceholder.volumes) { volume in
                        if volume.id != ServerSettingsPlaceholder.volumes.first?.id { Divider() }
                        volumeRow(volume)
                            .skeletonRow(isFirst: volume.id == ServerSettingsPlaceholder.volumes.first?.id)
                    }
                } else if let message = store.phase.errorMessage, store.volumes.isEmpty {
                    DSNote(
                        message,
                        kind: .error,
                        title: L10n.Common.loadFailedTitle,
                        actionTitle: L10n.Common.retry,
                        actionStyle: .link,
                        action: { store.send(.load) }
                    )
                } else if store.volumes.isEmpty {
                    HStack(alignment: .top, spacing: .space12) {
                        FolderTile(size: .size32, glyph: IconKit.drive, tint: .secondaryDS)
                        VStack(alignment: .leading, spacing: .space2) {
                            Text(L10n.UserDetail.volumesNone).type(.body2(.semibold), style: .primaryOnSurface)
                            Text(L10n.UserDetail.volumesNoneSubtitle).type(.body3(.regular), style: .secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .padding(.vertical, .space8)
                } else {
                    ForEach(store.volumes) { volume in
                        if volume.id != store.volumes.first?.id { Divider() }
                        volumeRow(volume)
                    }
                }
                Button {
                    store.send(.addVolumeButtonTapped)
                } label: {
                    DSButtonLabel(L10n.UserDetail.volumesAssign, icon: IconKit.plus)
                }
                .buttonStyle(.ds(.secondary, width: .full))
                .padding(.top, .space4)
                .disabled(store.phase != .loaded)
            }
        }
    }

    private func volumeRow(_ volume: UserVolume) -> some View {
        HStack(spacing: .space12) {
            FolderTile(size: .size32)
            VStack(alignment: .leading, spacing: .space2) {
                Text(volume.label).type(.body2(.semibold), style: .primaryOnSurface).lineLimit(1)
                Text(volume.path).type(.caption(.regular), style: .tertiary).lineLimit(1).truncationMode(.middle)
                DSChip(text: volume.accessMode.title, tone: volume.accessMode.chipTone, size: .small)
                    .padding(.top, .space4)
            }
            Spacer(minLength: .space8)
            Menu {
                Button { store.send(.editVolumeButtonTapped(volume)) } label: {
                    Label { Text(L10n.Common.edit) } icon: { IconKit.rename }
                }
                .tint(Color.primaryDS)
                Button(role: .destructive) { store.send(.removeVolumeButtonTapped(volume)) } label: {
                    Label { Text(L10n.Common.remove) } icon: { IconKit.delete }
                }
                .tint(Color.red)
            } label: {
                IconKit.ellipsis
                    .iconFrame(.size12)
                    .foregroundStyle(Color.primaryDS)
                    .frame(width: .size24, height: .size24)
                    .background(Color.buttonFill, in: Circle())
                    .frame(width: .size44, height: .size44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L10n.ApiTokens.menuAccessibilityLabel(volume.label))
        }
        .padding(.vertical, .space8)
    }
}

#Preview("Tabs: profile") {
    let state = previewDetailState(userID: "u2")
    ScrollView {
        ProfileTabView(store: Store(initialState: state) { UserDetailFeature() }, user: state.user)
    }
}

#Preview("Tabs: security") {
    let state = previewDetailState(userID: "u2", tab: .security)
    ScrollView {
        SecurityTabView(store: Store(initialState: state) { UserDetailFeature() }, user: state.user)
    }
}

#Preview("Tabs: volumes") {
    let state = previewDetailState(userID: "u2", tab: .volumes) {
        $0.volumes.volumes = IdentifiedArray(uniqueElements: UserVolume.previewVolumes(userID: "u2"))
        $0.volumes.phase = .loaded
    }
    ScrollView {
        VolumesTabView(store: Store(initialState: state.volumes) { UserVolumesFeature() })
    }
}

#Preview("Tabs: no volumes") {
    let state = previewDetailState(userID: "u2", tab: .volumes) { $0.volumes.phase = .loaded }
    ScrollView {
        VolumesTabView(store: Store(initialState: state.volumes) { UserVolumesFeature() })
    }
}
