import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct RegularUsersSettingsPane: View {
    @Bindable var store: StoreOf<UserManagementFeature>

    var body: some View {
        #if os(macOS)
            HStack(spacing: .zero) {
                RegularUsersList(store: store)
                    .frame(width: RegularUsersList.width)
                    .frame(maxHeight: .infinity)
                    .background(Color.macRow)
                Rectangle()
                    .fill(Color.macLine)
                    .frame(width: .borderWidthHairline)
                detailForm
            }
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.macLine)
                    .frame(height: .borderWidthHairline)
            }
            .padding(.top, .space16)
            .task { store.send(.onAppear) }
            .onChange(
                of: store.detailUserID == nil ? store.displayedUsers.first?.id : nil,
                initial: true
            ) { _, firstID in
                if let firstID {
                    store.send(.userTapped(firstID))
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
                .navigationDestination(isPresented: Binding(
                    get: { store.detailUserID != nil },
                    set: { isShown in
                        if !isShown {
                            store.send(.detailDismissed)
                        }
                    }
                )) {
                    PadPushedPage(
                        title: store.detailUser?.displayLabel ?? "",
                        onBack: { store.send(.detailDismissed) }
                    ) {
                        detailForm
                    }
                    .modifier(UserManagementDialogs(store: store, isActive: store.detailUserID != nil))
                }
        #endif
    }

    private var detailForm: some View {
        FormPage {
            if let user = store.detailUser {
                RegularUserDetailForm(store: store, user: user)
            }
        }
    }
}

private struct UserManagementDialogs: ViewModifier {
    let store: StoreOf<UserManagementFeature>
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: Binding(get: { isActive && store.createSheet != nil }, set: {
                if !$0 {
                    store.send(.createSheetDismissed)
                }
            })) {
                RegularCreateUserSheet(store: store)
            }
            .sheet(isPresented: Binding(get: { isActive && store.passwordSheet != nil }, set: {
                if !$0 {
                    store.send(.passwordSheetDismissed)
                }
            })) {
                RegularSetPasswordSheet(store: store)
            }
            .sheet(isPresented: Binding(get: { isActive && store.volumeSheet != nil }, set: {
                if !$0 {
                    store.send(.volumeSheetDismissed)
                }
            })) {
                RegularVolumeAssignSheet(store: store)
            }
            .dsAlert(isPresented: Binding(get: { isActive && store.volumeToRemove != nil }, set: { _ in })) {
                DSAlertSheet(
                    icon: .drive,
                    title: L10n.UserDetail.removeVolumeTitle,
                    message: store.volumeToRemove.map { L10n.UserDetail.removeVolumeMessage($0.label) },
                    confirmTitle: L10n.Common.remove,
                    dismissTitle: L10n.Common.cancel,
                    role: .destructive,
                    closeAccessibilityLabel: L10n.Common.close,
                    onConfirm: { store.send(.removeVolumeConfirmed) },
                    onDismiss: { store.send(.removeVolumeCancelled) }
                )
            }
            .dsAlert(isPresented: Binding(get: { isActive && store.userToGrantAdmin != nil }, set: { _ in })) {
                DSAlertSheet(
                    icon: .shield,
                    title: L10n.UserDetail.grantAdminTitle,
                    message: store.userToGrantAdmin.map { L10n.UserDetail.grantAdminMessage($0.displayLabel) },
                    confirmTitle: L10n.UserDetail.roleGrantAdmin,
                    dismissTitle: L10n.Common.cancel,
                    role: .standard,
                    closeAccessibilityLabel: L10n.Common.close,
                    onConfirm: { store.send(.grantAdminConfirmed) },
                    onDismiss: { store.send(.grantAdminCancelled) }
                )
            }
            .dsAlert(isPresented: Binding(get: { isActive && store.isConfirmingSecurityReset }, set: { _ in })) {
                securityResetAlert(store: store)
            }
            .dsAlert(isPresented: Binding(get: { isActive && store.userToDelete != nil }, set: { _ in })) {
                DSAlertSheet(
                    icon: .delete,
                    title: L10n.UserDetail.removeUserTitle,
                    message: store.userToDelete.map { L10n.UserDetail.removeUserMessage($0.displayLabel) },
                    confirmTitle: L10n.Common.remove,
                    dismissTitle: L10n.Common.cancel,
                    role: .destructive,
                    closeAccessibilityLabel: L10n.Common.close,
                    onConfirm: { store.send(.deleteUserConfirmed) },
                    onDismiss: { store.send(.deleteUserCancelled) }
                )
            }
    }
}

#Preview("Users") {
    var state = UserManagementFeature.State(
        serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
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
        serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
        currentUserID: "u1"
    )
    state.users = IdentifiedArray(uniqueElements: User.previewManagedUsers)
    state.phase = .loaded
    state.userToGrantAdmin = User.previewManagedUsers.first
    return RegularUsersSettingsPane(store: Store(initialState: state) { UserManagementFeature() } withDependencies: {
        $0.filesClient = .previewValue
    })
    .previewCanvas(.settingsPane)
}
