import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let avatarSize: CGFloat = .size56
    static let fieldWidth: CGFloat = 300
    static let tallRowHeight: CGFloat = .size64
}

struct RegularUserDetailTools: View {
    let store: StoreOf<UserDetailFeature>

    var body: some View {
        switch store.tab {
        case .profile:
            if store.isProfileDirty {
                Button(L10n.TrashSettings.discardButton) { store.send(.discardProfileButtonTapped) }
                    .buttonStyle(.ds(.secondary))
                    .disabled(store.isSavingProfile)
            }
            RegularPaneSaveButton(
                title: L10n.UserDetail.profileSave,
                isSaving: store.isSavingProfile,
                isEnabled: store.isProfileSaveEnabled
            ) { store.send(.saveProfileButtonTapped) }
        case .volumes:
            Button(L10n.UserDetail.volumesAssign) { store.send(.volumes(.addVolumeButtonTapped)) }
                .buttonStyle(.ds(.primary))
        case .security:
            EmptyView()
        }
    }
}

struct RegularUserDetailForm: View {
    @Bindable var store: StoreOf<UserDetailFeature>
    let hasVolumesTab: Bool

    private var user: User {
        store.user
    }

    private var tabs: [UserDetailFeature.DetailTab] {
        UserDetailFeature.DetailTab.allCases.filter { $0 != .volumes || hasVolumesTab }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space16) {
            header
                .padding(.bottom, .space16)
            switch store.tab {
            case .profile: profileTab
            case .security: securityTab
            case .volumes: volumesTab
            }
        }
    }

    private var header: some View {
        HStack(spacing: .space12) {
            AvatarView.person(user.displayLabel, size: Metrics.avatarSize)
            VStack(alignment: .leading, spacing: .space4) {
                Text(user.displayLabel)
                    .type(.headline4)
                    .accessibilityAddTraits(.isHeader)
                Text(user.email ?? "")
                    .type(.body3(.regular), style: .secondary)
            }
            .lineLimit(1)
            Spacer(minLength: .space16)
            DSSegmentedControl(
                L10n.UserManagement.tabProfile,
                options: tabs,
                selection: $store.tab.sending(\.tabChanged)
            ) { $0.title }
        }
        .padding(.horizontal, .space4)
    }

    private var profileTab: some View {
        VStack(alignment: .leading, spacing: .space8) {
            FormGroup(L10n.UserDetail.sectionGeneralInfo) {
                profileFieldRows
            }
            .disabled(store.isSavingProfile)
            #if os(macOS)
                RegularUserDetailTools(store: store)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            #endif
            FormGroup(L10n.UserDetail.sectionRoles) {
                roleRow
            }
            .padding(.top, .space8)
            if !store.isOwnAccount {
                dangerZone
                    .padding(.top, .space16)
            }
        }
    }

    @ViewBuilder
    private var profileFieldRows: some View {
        profileField(
            L10n.UserDetail.profileDisplayNameField,
            prompt: L10n.UserDetail.profileDisplayNamePlaceholder,
            text: $store.editDisplayName,
            capitalization: .words
        )
        profileField(
            L10n.UserDetail.profileUsernameField,
            prompt: L10n.UserDetail.profileUsernamePlaceholder,
            text: $store.editUsername,
            error: store.profileUsernameError
        )
        profileField(
            L10n.UserDetail.profileEmailField,
            prompt: L10n.Common.emailPlaceholder,
            text: $store.editEmail,
            error: store.profileEmailError,
            keyboard: .emailAddress
        )
    }

    private var roleRow: some View {
        FormRow {
            FormRowTitle(
                title: L10n.UserDetail.roleAdmin,
                subtitle: user.isAdmin ? L10n.UserDetail.roleAdminLocked : L10n.UserDetail.roleAdminSubtitle,
                icon: IconKit.shield
            )
        } control: {
            if store.isUpdatingRoles {
                DSSpinner(size: .small)
            } else if !user.isAdmin {
                Button(L10n.UserDetail.roleGrantAdmin) { store.send(.grantAdminButtonTapped) }
                    .buttonStyle(.ds(.secondary, size: .small))
            }
        }
        .frame(minHeight: Metrics.tallRowHeight)
    }

    private var dangerZone: some View {
        VStack(alignment: .leading, spacing: .space8) {
            Text(L10n.UserDetail.dangerZoneTitle)
                .type(.body2(.semibold))
                .foregroundStyle(Color.negativeText)
                .padding(.horizontal, .space4)
                .accessibilityAddTraits(.isHeader)
            FormGroup {
                FormRow {
                    FormRowTitle(
                        title: L10n.UserDetail.dangerZoneRemoveUser,
                        subtitle: L10n.UserDetail.dangerZoneSubtitle,
                        icon: IconKit.delete
                    )
                } control: {
                    Button(L10n.UserDetail.dangerZoneRemoveUser, role: .destructive) {
                        store.send(.deleteUserButtonTapped(user))
                    }
                    .buttonStyle(.ds(.secondary, size: .small))
                }
                .frame(minHeight: Metrics.tallRowHeight)
            }
        }
    }

    private var securityTab: some View {
        VStack(alignment: .leading, spacing: .space16) {
            FormGroup(L10n.UserDetail.sectionLocalPassword) {
                FormRow {
                    RegularFormIconLabel(
                        user.hasLocalPassword ? L10n.UserDetail.passwordHasLocal : L10n.UserDetail.passwordSSOOnly,
                        icon: IconKit.lock
                    )
                    .fixedSize(horizontal: false, vertical: true)
                } control: {
                    Button(
                        user.hasLocalPassword
                            ? L10n.UserDetail.passwordReset
                            : L10n.UserDetail.passwordSet
                    ) {
                        store.send(.setPasswordButtonTapped)
                    }
                    .buttonStyle(.ds(.secondary, size: .small))
                }
            }
            let recoveryRows = store.isOwnAccount ? [] : UserRecoveryRow.rows(for: user)
            if !recoveryRows.isEmpty {
                FormGroup(L10n.UserDetail.sectionAccountRecovery) {
                    ForEach(recoveryRows) { row in
                        FormRow {
                            FormRowTitle(title: row.title, subtitle: row.subtitle, icon: row.icon)
                        } control: {
                            Button(
                                row.reset.actionTitle,
                                role: row.reset.buttonRole
                            ) {
                                store.send(.securityResetButtonTapped(row.reset))
                            }
                            .buttonStyle(.ds(.secondary, size: .small))
                            .disabled(store.isResettingSecurity)
                        }
                        .frame(minHeight: Metrics.tallRowHeight)
                    }
                }
            }
            FormGroup(L10n.UserDetail.sectionSSO) {
                if user.oidcMethods.isEmpty {
                    FormRow {
                        RegularFormIconLabel(L10n.UserDetail.ssoNone, icon: IconKit.web)
                    } control: {
                        EmptyView()
                    }
                }
                ForEach(Array(user.oidcMethods.enumerated()), id: \.offset) { _, method in
                    FormRow {
                        RegularFormIconLabel(method.provider ?? L10n.UserDetail.ssoBadge, icon: IconKit.web)
                    } control: {
                        DSChip(text: L10n.UserDetail.ssoLinked, tone: .green)
                    }
                }
            }
        }
    }

    private var volumesTab: some View {
        VStack(alignment: .leading, spacing: .space8) {
            FormGroup(L10n.UserDetail.sectionAssignedVolumes, info: [L10n.UserDetail.volumesFootnote]) {
                if store.volumes.phase == .loading {
                    ForEach(ServerSettingsPlaceholder.volumes) { volume in
                        volumeRow(volume)
                            .skeletonRow(isFirst: volume.id == ServerSettingsPlaceholder.volumes.first?.id)
                    }
                } else if store.volumes.volumes.isEmpty {
                    FormRow {
                        Text(L10n.UserDetail.volumesNone).foregroundStyle(Color.secondaryDS)
                    } control: {
                        EmptyView()
                    }
                } else {
                    ForEach(store.volumes.volumes) { volume in
                        volumeRow(volume)
                    }
                }
            }
            #if os(macOS)
                RegularUserDetailTools(store: store)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            #endif
        }
    }

    private func volumeRow(_ volume: UserVolume) -> some View {
        FormRow {
            HStack(spacing: .space12) {
                ItemIcon(kind: "", isDirectory: true)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(volume.label)
                    Text(volume.path)
                        .type(.body3(.regular), style: .secondary)
                        .monospaced()
                        .lineLimit(1)
                        .truncationMode(.middle)
                    DSChip(text: volume.accessMode.title, tone: .gray)
                        .padding(.top, .space4)
                }
            }
        } control: {
            HStack(spacing: .space8) {
                Button(L10n.Common.edit) { store.send(.volumes(.editVolumeButtonTapped(volume))) }
                    .buttonStyle(.ds(.secondary, size: .small))
                    .accessibilityLabel(L10n.UserDetail.volumeEditAccessibility(volume.label))
                Button(L10n.Common.remove, role: .destructive) {
                    store.send(.volumes(.removeVolumeButtonTapped(volume)))
                }
                .buttonStyle(.ds(.secondary, size: .small))
                .accessibilityLabel(L10n.UserDetail.volumeRemoveAccessibility(volume.label))
            }
        }
        .frame(minHeight: Metrics.tallRowHeight)
    }

    private func profileField(
        _ title: String,
        prompt: String,
        text: Binding<String>,
        error: String? = nil,
        keyboard: UIKeyboardType = .default,
        capitalization: TextInputAutocapitalization = .never
    ) -> some View {
        FormRow(title) {
            DSTextField(title, text: text, prompt: prompt, error: store.isProfileDirty ? error : nil)
                .keyboardType(keyboard)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
                .frame(width: Metrics.fieldWidth)
        }
    }
}

@MainActor
private func userDetailPreview(_ tab: UserDetailFeature.DetailTab) -> some View {
    var state = previewDetailState(userID: "u2", tab: tab)
    state.volumes.phase = .loaded
    state.volumes.volumes = [UserVolume(
        id: "v1",
        userId: "u2",
        label: "Media",
        path: "/mnt/media",
        accessMode: .readonly
    )]
    return RegularUserDetailForm(store: Store(initialState: state) { EmptyReducer() }, hasVolumesTab: true)
        .padding(.space32)
        .previewCanvasWidth(.table)
        .background(Color.regularCard)
}

#Preview("Profile") {
    userDetailPreview(.profile)
}

#Preview("Security") {
    userDetailPreview(.security)
}

#Preview("Volumes") {
    userDetailPreview(.volumes)
}
