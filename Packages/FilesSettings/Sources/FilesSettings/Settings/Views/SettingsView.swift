import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesServerSettings
import FilesSupport
import FolderPickerFeature
import Localization
import NXTSwiftUI
import SwiftUI

private enum Metrics {
    /// Settings rows are sparser than file rows, so on macOS they get a little more height.
    static let macRowVerticalPadding: CGFloat = .space16
    /// Room under the version footer so the last rows clear the floating tab bar comfortably.
    static let listBottomPadding: CGFloat = .space48
}

public struct SettingsView: View {
    @Bindable var store: StoreOf<SettingsFeature>

    public init(store: StoreOf<SettingsFeature>) {
        self.store = store
    }

    /// One toast host for the whole Settings navigation stack. User Management raises success
    /// messages from two levels down (the list and the pushed user detail); hosting the toast
    /// here, above every `.navigationDestination`, is the only spot a bottom overlay isn't
    /// occluded by a pushed screen, so those two views don't each need their own.
    @State private var userManagementToast: DSToastMessage?
    /// View local filter for the settings list: no reducer state needed, it only hides rows.
    @State private var settingsSearch = ""

    private var filter: SettingsSearchFilter {
        SettingsSearchFilter(query: settingsSearch)
    }

    @Environment(\.isSplitViewDetail) private var isSplitViewDetail
    @Environment(\.isRegularLayout) private var isRegularLayout

    /// Top padding for the pinned title, so it lines up with the other tabs. Those carry a
    /// toolbar button that reserves nav bar height; Settings has none, so it pads to match.
    /// `.size44` aligns on iOS 18 through 25; iOS 26's taller glass nav bar reserves ~10pt more,
    /// measured against the Downloads tab title. On iPad (the split view detail) there's no such
    /// reserved nav bar, so the padding is just dead space above the title.
    private var titleTopPadding: CGFloat {
        if isSplitViewDetail {
            return 0
        }
        if #available(iOS 26.0, macOS 26.0, *) {
            return .size44 + .space8 + .space2
        }
        return .size44
    }

    // Each confirmation sheet is dismiss disabled and only closes through one
    // of `DSAlertSheet`'s own buttons, which drive the reducer directly.

    private var isConfirmingRemoveAllDownloads: Binding<Bool> {
        .shown(store.storage.removeAllDownloadsPhase.isConfirming)
    }

    private var isConfirmingClearCache: Binding<Bool> {
        .shown(store.storage.clearCachePhase.isConfirming)
    }

    private var isConfirmingRemoveOffline: Binding<Bool> {
        .shown(store.offline.removeOfflinePhase.isConfirming)
    }

    /// The Mac shows Change Password as a window sheet (`AccountConfirmations`), opened from the
    /// sidebar's account popover, so Settings never pushes it there.
    private var changePasswordDestination: Binding<StoreOf<ChangePasswordFeature>?> {
        AccountConfirmations.isHostedByWindow
            ? .constant(nil)
            : $store.scope(
                state: \.security.changePassword,
                action: \.security.changePassword
            )
    }

    private var twoFactorDestination: Binding<StoreOf<TwoFactorFeature>?> {
        AccountConfirmations.isHostedByWindow
            ? .constant(nil)
            : $store.scope(state: \.security.twoFactor, action: \.security.twoFactor)
    }

    private var apiTokensDestination: Binding<StoreOf<APITokensFeature>?> {
        $store.scope(state: \.security.apiTokens, action: \.security.apiTokens)
    }

    public var body: some View {
        root
        #if os(iOS)
            .tint(Color.accent)
        #endif
            .dsToast(userManagementToastBinding)
            .onChange(of: store.admin.userManagement?.toast) { _, toast in
                guard let toast else { return }
                userManagementToast = .success(toast)
            }
        #if os(macOS)
            // The Settings window is its own window on the Mac, away from the main window's toast.
            .featureToast(error: store.account.hasAccountChangeFailed ? L10n.Settings.accountChangeFailed : nil)
        #endif
    }

    @ViewBuilder
    private var root: some View {
        #if os(macOS)
            windowChrome(MacSettingsRoot(store: store))
        #else
            if isRegularLayout {
                windowChrome(RegularSettingsRoot(store: store))
            } else {
                compactRoot
            }
        #endif
    }

    #if os(iOS)
        private var compactRoot: some View {
            NavigationStack(path: $store.pages.sending(\.pagesChanged)) {
                windowChrome(
                    userManagementDestination(
                        serverDetailsDestination(
                            apiTokensDestinationView(twoFactorDestinationView(changePasswordDestinationView(
                                settingsList {
                                    SettingsAccountsSection(store: store)
                                    SettingsSecuritySection(store: store)
                                    SettingsProfileSection(store: store)
                                    SettingsServerStorageSection(store: store)
                                    SettingsMenuSection(store: store) { store.send(.pagesChanged(store.pages + [$0])) }
                                    SettingsSignOutSection(store: store)
                                }
                                .navigationDestination(for: SettingsPage.self) { page in
                                    subpage(page)
                                }
                            )))
                        )
                    )
                )
            }
        }
    #endif

    private func settingsList(@ViewBuilder _ sections: () -> some View) -> some View {
        DSGroupedList {
            sections()
        }
        .groupedListRowVerticalPadding(Metrics.macRowVerticalPadding)
        .scrollContentBackground(.hidden)
        .settingsSectionSpacing()
        .contentMargins(.bottom, Metrics.listBottomPadding, for: .scrollContent)
        .backgroundGradient()
        .dismissKeyboardOnTap()
        #if os(iOS)
            .safeAreaInset(edge: .top, spacing: 0) {
                PinnedTitleSearchHeader(
                    title: L10n.Settings.navigationTitle,
                    searchText: $settingsSearch,
                    extraTopPadding: titleTopPadding,
                    shouldShowSearchField: false
                )
            }
            // Title lives in the pinned header (see `PinnedTitleSearchHeader`).
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
        #else
            // The Settings window names itself; it has no pinned header.
            .navigationTitle(L10n.Settings.navigationTitle)
        #endif
    }

    private func serverDetailsDestination(_ content: some View) -> some View {
        content.navigationDestination(item: $store.scope(
            state: \.admin.serverDetails,
            action: \.admin.serverDetails
        )) { serverDetailsStore in
            ServerDetailsView(store: serverDetailsStore, availability: store.serverInfo.availability)
        }
    }

    private func apiTokensDestinationView(_ content: some View) -> some View {
        content.navigationDestination(item: apiTokensDestination) { apiTokensStore in
            APITokensView(store: apiTokensStore)
        }
    }

    private func twoFactorDestinationView(_ content: some View) -> some View {
        content.navigationDestination(item: twoFactorDestination) { twoFactorStore in
            TwoFactorView(store: twoFactorStore)
        }
    }

    private func changePasswordDestinationView(_ content: some View) -> some View {
        content.navigationDestination(item: changePasswordDestination) { changePasswordStore in
            ChangePasswordView(store: changePasswordStore)
        }
    }

    private func offlineDestination(_ content: some View) -> some View {
        content.navigationDestination(item: $store.scope(
            state: \.offline.offlineManage,
            action: \.offline.offlineManage
        )) { manageStore in
            OfflineManageView(store: manageStore)
        }
    }

    private func userManagementDestination(_ content: some View) -> some View {
        content.navigationDestination(item: $store.scope(
            state: \.admin.userManagement,
            action: \.admin.userManagement
        )) { userManagementStore in
            UserManagementView(store: userManagementStore)
        }
    }

    /// One section page, with the screens its rows push declared on it so they stack above it.
    @ViewBuilder
    private func subpage(_ page: SettingsPage) -> some View {
        switch page {
        case .general:
            SettingsSubpage(title: page.title) { GeneralSettingsSection(store: store, filter: filter) }
        case .display:
            SettingsSubpage(title: page.title) { DisplaySettingsSection(store: store, filter: filter) }
        case .folders:
            SettingsSubpage(title: page.title) { FoldersSettingsSection(store: store, filter: filter) }
        case .storage:
            SettingsSubpage(title: page.title) { StorageSettingsSection(store: store, filter: filter) }
        case .offline:
            offlineDestination(SettingsSubpage(title: page.title) {
                OfflineSettingsSection(store: store, filter: filter)
            })
        case .administration:
            SettingsSubpage(title: page.title) { SettingsServerAdminSection(store: store) }
                .modifier(SettingsAdminDestinations(store: store))
        case .serverInfo:
            SettingsSubpage(title: page.title) { SettingsServerInfoSection(store: store) }
        case .sharedFiles:
            SettingsSubpage(title: page.title) {
                SettingsUploadDefaultsSection(
                    store: store.scope(state: \.uploadDefaults, action: \.uploadDefaults),
                    filter: filter
                )
            }
        case .support:
            SettingsSubpage(title: page.title) { SupportSettingsSection(filter: filter) }
        case .legal:
            SettingsSubpage(title: page.title) { LegalSettingsSection(filter: filter) }
        case .licenses:
            LicensesView()
        }
    }

    private var removeAllDownloadsSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .delete,
            title: L10n.Settings.removeAllDownloadsTitle,
            message: L10n.Settings.removeAllDownloadsMessage,
            confirmTitle: L10n.Settings.removeAllDownloadsConfirm,
            role: .destructive,
            onConfirm: { store.send(.storage(.removeAllDownloadsConfirmed)) },
            onDismiss: { store.send(.storage(.removeAllDownloadsCancelled)) }
        )
    }

    private var clearCacheSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .delete,
            title: L10n.Settings.clearCacheTitle,
            message: L10n.Settings.clearCacheMessage,
            confirmTitle: L10n.Settings.clearCacheConfirm,
            role: .destructive,
            onConfirm: { store.send(.storage(.clearCacheConfirmed)) },
            onDismiss: { store.send(.storage(.clearCacheCancelled)) }
        )
    }

    private var removeOfflineSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .delete,
            title: L10n.Offline.removeConfirmTitle,
            message: L10n.Offline.removeConfirmMessage,
            confirmTitle: L10n.Offline.removeConfirm,
            role: .destructive,
            onConfirm: { store.send(.offline(.removeOfflineConfirmed)) },
            onDismiss: { store.send(.offline(.removeOfflineCancelled)) }
        )
    }

    /// Confirmations, sheets and the load task, attached once around the whole Settings UI.
    private func windowChrome(_ content: some View) -> some View {
        content
            // On the Mac the main window hosts these too, for its sidebar account menu; whichever
            // window raised a prompt shows it.
            .modifier(AccountConfirmations(store: store))
            .dsSheet(item: $store.scope(
                state: \.security.clientCertificate,
                action: \.security.clientCertificate
            )) { certificateStore in
                ClientCertificateSheet(store: certificateStore)
            }
            .dsAlert(isPresented: isConfirmingRemoveAllDownloads) {
                removeAllDownloadsSheet
            }
            .dsAlert(isPresented: isConfirmingClearCache) {
                clearCacheSheet
            }
            .modifier(TipJarPresentation(store: store, host: .settings))
            .modifier(SettingsSavedToast(store: store))
            .modifier(FolderPickerSheets(store: store))
            .sheet(item: $store.scope(
                state: \.offline.offlineSelection,
                action: \.offline.offlineSelection
            )) { selectionStore in
                if isRegularLayout {
                    RegularOfflineSelectionSheet(store: selectionStore)
                } else {
                    OfflineSelectionView(store: selectionStore)
                }
            }
            .dsAlert(isPresented: isConfirmingRemoveOffline) {
                removeOfflineSheet
            }
            .task {
                store.send(.onAppear)
            }
            .onChange(of: store.offlineProgress.phase) { _, phase in
                if phase == .completed {
                    store.send(.offline(.refreshOfflineSize))
                }
            }
    }

    private var userManagementToastBinding: Binding<DSToastMessage?> {
        Binding(
            get: { userManagementToast },
            set: { newValue in
                userManagementToast = newValue
                if newValue == nil {
                    store.send(.admin(.userManagement(.presented(.toastDismissed))))
                }
            }
        )
    }
}

#Preview("Settings") {
    NavigationStack {
        SettingsView(store: Store(initialState: .preview) { SettingsFeature() })
    }
}

/// Here rather than on their sections: a sheet attached inside a `List` section may not present.
private struct FolderPickerSheets: ViewModifier {
    @Bindable var store: StoreOf<SettingsFeature>

    func body(content: Content) -> some View {
        content
            .sheet(item: $store.scope(
                state: \.uploadDefaults.folderPicker,
                action: \.uploadDefaults.folderPicker
            )) { pickerStore in
                DestinationPickerView(store: pickerStore)
            }
            .sheet(item: $store.scope(
                state: \.filePreferences.launchFolderPicker,
                action: \.preferences.launchFolderPicker
            )) { pickerStore in
                DestinationPickerView(store: pickerStore)
            }
    }
}
