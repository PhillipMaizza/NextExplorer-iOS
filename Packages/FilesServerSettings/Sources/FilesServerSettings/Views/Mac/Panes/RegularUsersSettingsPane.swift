import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

public struct RegularUsersSettingsPane: View {
    @Bindable var store: StoreOf<UserManagementFeature>

    public init(store: StoreOf<UserManagementFeature>) {
        self.store = store
    }

    public var body: some View {
        #if os(macOS)
            HStack(spacing: .zero) {
                RegularUsersList(store: store)
                    .frame(width: RegularUsersList.width)
                    .frame(maxHeight: .infinity)
                    .background(Color.regularRow)
                Rectangle()
                    .fill(Color.regularLine)
                    .frame(width: .borderWidthHairline)
                detailForm
            }
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.regularLine)
                    .frame(height: .borderWidthHairline)
            }
            .padding(.top, .space16)
            .task { store.send(.onAppear) }
            .onChange(
                of: store.detailUserID == nil ? store.displayedUsers.first?.id : nil,
                initial: true
            ) { _, firstID in
                if let firstID {
                    store.send(.userButtonTapped(firstID))
                }
            }
            .modifier(UserManagementDialogs(store: store, isActive: true))
        #else
            RegularUsersList(store: store)
                .padding(.horizontal, PaneInset.header - .space12)
                .padding(.top, .space16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .task { store.send(.onAppear) }
                .modifier(UserManagementDialogs(store: store, isActive: store.detailUserID == nil))
                .navigationDestination(isPresented: .shown(
                    store.detailUserID != nil,
                    onDismiss: { store.send(.detailDismissed) }
                )) {
                    PadPushedPage(
                        title: nil,
                        canGoBack: { !store.hasUnsavedProfile },
                        onBack: { store.send(.detailBackButtonTapped) },
                        onBlocked: { store.send(.detailBackButtonTapped) }
                    ) {
                        if let detailStore = store.scope(state: \.detail, action: \.detail.presented) {
                            RegularUserDetailTools(store: detailStore)
                        }
                    } content: {
                        detailForm
                    }
                    .modifier(UserManagementDialogs(store: store, isActive: true))
                }
        #endif
    }

    private var detailForm: some View {
        FormPage {
            if store.detailUserID != nil, let detailStore = store.scope(state: \.detail, action: \.detail.presented) {
                RegularUserDetailForm(store: detailStore, hasVolumesTab: store.isUserVolumesEnabled == true)
                    .modifier(UserDetailDialogs(store: detailStore))
            }
        }
    }
}

private struct UserManagementDialogs: ViewModifier {
    let store: StoreOf<UserManagementFeature>
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: .shown(
                isActive && store.createSheet != nil,
                onDismiss: { store.send(.createSheetDismissed) }
            )) {
                RegularCreateUserSheet(store: store)
            }
            .sheet(isPresented: .shown(
                isActive && store.passwordSheet != nil,
                onDismiss: { store.send(.passwordSheetDismissed) }
            )) {
                RegularSetPasswordSheet(store: store)
            }
            .dsAlert(isShown: isActive && store.isAskingToLeave) {
                .unsavedChanges(
                    canSave: store.detail?.isProfileSaveEnabled == true,
                    onSave: { store.send(.leaveSaveConfirmed) },
                    onDiscard: { store.send(.leaveDiscardConfirmed) },
                    onCancel: { store.send(.leaveCancelled) }
                )
            }
    }
}

private struct UserDetailDialogs: ViewModifier {
    let store: StoreOf<UserDetailFeature>

    private var grantAdminSheet: DSAlertSheet {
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

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: .shown(
                store.volumes.sheet != nil,
                onDismiss: { store.send(.volumes(.volumeSheetDismissed)) }
            )) {
                RegularVolumeAssignSheet(store: store.scope(state: \.volumes, action: \.volumes))
            }
            .dsAlert(isPresented: .shown(store.volumes.volumeToRemove != nil)) {
                removeVolumeAlert(store: store.scope(state: \.volumes, action: \.volumes))
            }
            .dsAlert(isPresented: .shown(store.confirmation?.grantAdmin != nil)) {
                grantAdminSheet
            }
            .dsAlert(isPresented: .shown(store.isConfirmingSecurityReset)) {
                securityResetAlert(store: store)
            }
            .dsAlert(isPresented: .shown(store.confirmation?.delete != nil)) {
                removeUserAlert(store: store)
            }
    }
}

#Preview("Users") {
    var state = UserManagementFeature.State(
        serverURL: SampleServer.url,
        currentUserID: "u1"
    )
    state.users = IdentifiedArray(uniqueElements: User.previewManagedUsers)
    state.phase = .loaded
    return RegularUsersSettingsPane(store: Store(initialState: state) { UserManagementFeature() } withDependencies: {
        $0.filesClient = .previewValue
    })
    .previewCanvas(.settingsPane)
}

#Preview("Users: grant admin alert") {
    var state = UserManagementFeature.State(
        serverURL: SampleServer.url,
        currentUserID: "u1"
    )
    state.users = IdentifiedArray(uniqueElements: User.previewManagedUsers)
    state.phase = .loaded
    state.detail = previewDetailState(userID: "u2") { $0.confirmation = .grantAdmin($0.user) }
    return RegularUsersSettingsPane(store: Store(initialState: state) { UserManagementFeature() } withDependencies: {
        $0.filesClient = .previewValue
    })
    .previewCanvas(.settingsPane)
}
