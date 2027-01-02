import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

private typealias Metrics = UserDetailMetrics

/// The admin user detail screen (web `UserDetail`). Pushed onto the Settings navigation
/// stack by `UserManagementView`. Profile, Security and Volumes tabs, the last only with the
/// `USER_VOLUMES` feature.
struct UserDetailView: View {
    let hasVolumesTab: Bool
    @Bindable var store: StoreOf<UserDetailFeature>
    @State private var isNameScrolledAway = false

    private var tabs: [UserDetailFeature.DetailTab] {
        hasVolumesTab ? UserDetailFeature.DetailTab.allCases : [.profile, .security]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                header(store.user)

                DSSegmentedControl(
                    options: tabs,
                    selection: $store.tab.sending(\.tabChanged),
                    label: { $0.title }
                )

                switch store.tab {
                case .profile:
                    ProfileTabView(store: store, user: store.user)
                case .security:
                    SecurityTabView(store: store, user: store.user)
                case .volumes:
                    if let failure = store.state.failure(of: .removingVolume) {
                        DSNote(failure.message, kind: .error, title: store.state.title(for: failure))
                    }
                    VolumesTabView(store: store.scope(state: \.volumes, action: \.volumes))
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.contentSpacing)
        }
        .backgroundGradient(bottomEdge: .faded)
        .settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.UserDetail.profileSave,
            isSaving: store.isSavingProfile,
            isSaveEnabled: store.isProfileSaveEnabled,
            isDirty: store.isProfileDirty,
            errorMessage: store.state.failure(of: .savingProfile)?.message,
            onSave: { store.send(.saveProfileButtonTapped) },
            onDiscard: { store.send(.discardProfileButtonTapped) }
        ), isShown: store.tab == .profile)
        .onScrollGeometryChange(for: Bool.self) {
            $0.contentOffset.y + $0.contentInsets.top > .size48
        } action: { _, isScrolledAway in
            withAnimation(DSMotion.quickFade) { isNameScrolledAway = isScrolledAway }
        }
        .navigationTitle(isNameScrolledAway ? store.user.displayLabel : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.tab == .volumes {
                ToolbarItem(placement: .topBarTrailing) {
                    InfoSheetButton(
                        title: L10n.UserDetail.sectionAssignedVolumes,
                        message: L10n.UserDetail.volumesFootnote
                    )
                }
            }
        }
        .dsSheet(isPresented: volumeSheetPresented) {
            VolumeAssignSheet(store: store.scope(state: \.volumes, action: \.volumes))
        }
        .dsAlert(isPresented: removeVolumeAlertPresented) {
            removeVolumeAlert(store: store.scope(state: \.volumes, action: \.volumes))
        }
        .dsAlert(isPresented: grantAdminAlertPresented) {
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
        .dsAlert(isPresented: securityResetAlertPresented) {
            securityResetAlert(store: store)
        }
        .dsAlert(isPresented: deleteAlertPresented) {
            removeUserAlert(store: store)
        }
    }

    private func header(_ user: User) -> some View {
        HStack(spacing: Metrics.cardSpacing) {
            AvatarView.person(user.displayLabel, size: Metrics.avatarSize)
            VStack(alignment: .leading, spacing: .space2) {
                HStack(spacing: .space8) {
                    Text(user.displayLabel)
                        .type(.headline3, style: .primaryOnSurface)
                        .lineLimit(1)
                    if user.isAdmin {
                        AdminTag()
                    }
                }
                if let email = user.email {
                    Text(email).type(.body3(.regular), style: .secondary).lineLimit(1).truncationMode(.middle)
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Sheet bindings

    private var volumeSheetPresented: Binding<Bool> {
        .shown(store.volumes.sheet != nil, onDismiss: { store.send(.volumes(.volumeSheetDismissed)) })
    }

    /// Both confirmation sheets are dismiss disabled and only close through one
    /// of `DSAlertSheet`'s own buttons, which drive the reducer directly.
    private var removeVolumeAlertPresented: Binding<Bool> {
        .shown(store.volumes.volumeToRemove != nil)
    }

    private var securityResetAlertPresented: Binding<Bool> {
        .shown(store.isConfirmingSecurityReset)
    }

    private var grantAdminAlertPresented: Binding<Bool> {
        .shown(store.confirmation?.grantAdmin != nil)
    }

    /// Lives here, not on the list view: the "Remove User" button is in this screen's Danger
    /// Zone, so the confirmation must present over the detail page. Attached to the list it
    /// surfaced one navigation level below, behind the pushed detail.
    private var deleteAlertPresented: Binding<Bool> {
        .shown(store.confirmation?.delete != nil)
    }
}

func previewDetailState(
    userID: User.ID,
    tab: UserDetailFeature.DetailTab = .profile,
    mutate: (inout UserDetailFeature.State) -> Void = { _ in }
) -> UserDetailFeature.State {
    let users = User.previewManagedUsers
    var state = UserDetailFeature.State(
        serverURL: SampleServer.url,
        user: users.first { $0.id == userID } ?? users[0],
        otherUsers: users.filter { $0.id != userID },
        isOwnAccount: userID == "u1"
    )
    state.tab = tab
    mutate(&state)
    return state
}

#Preview("Detail: profile") {
    NavigationStack {
        UserDetailView(hasVolumesTab: true, store: Store(initialState: previewDetailState(userID: "u2")) {
            UserDetailFeature()
        } withDependencies: { $0.filesClient = .previewValue })
    }
}

#Preview("Detail: security (SSO only)") {
    NavigationStack {
        UserDetailView(
            hasVolumesTab: true,
            store: Store(initialState: previewDetailState(userID: "u3", tab: .security)) {
                UserDetailFeature()
            } withDependencies: { $0.filesClient = .previewValue }
        )
    }
}

#Preview("Detail: volumes") {
    NavigationStack {
        UserDetailView(hasVolumesTab: true, store: Store(initialState: previewDetailState(userID: "u2", tab: .volumes) {
            $0.volumes.volumes = IdentifiedArray(uniqueElements: UserVolume.previewVolumes(userID: "u2"))
            $0.volumes.phase = .loaded
        }) { UserDetailFeature() } withDependencies: { $0.filesClient = .previewValue })
    }
}

#Preview("Detail: volumes loading") {
    NavigationStack {
        UserDetailView(hasVolumesTab: true, store: Store(initialState: previewDetailState(userID: "u2", tab: .volumes) {
            $0.volumes.phase = .loading
        }) { UserDetailFeature() } withDependencies: { $0.filesClient = .previewValue })
    }
}

#Preview("Detail: admin viewing self") {
    NavigationStack {
        UserDetailView(hasVolumesTab: false, store: Store(initialState: previewDetailState(userID: "u1")) {
            UserDetailFeature()
        } withDependencies: { $0.filesClient = .previewValue })
    }
}

#Preview("Detail: grant admin confirmation") {
    NavigationStack {
        UserDetailView(hasVolumesTab: true, store: Store(initialState: previewDetailState(userID: "u2") {
            $0.confirmation = .grantAdmin($0.user)
        }) { UserDetailFeature() } withDependencies: { $0.filesClient = .previewValue })
    }
}

#Preview("Detail: error banner") {
    NavigationStack {
        UserDetailView(hasVolumesTab: true, store: Store(initialState: previewDetailState(userID: "u2") {
            $0.failure = .init(operation: .savingProfile, message: "Email already in use.")
        }) { UserDetailFeature() } withDependencies: { $0.filesClient = .previewValue })
    }
}
