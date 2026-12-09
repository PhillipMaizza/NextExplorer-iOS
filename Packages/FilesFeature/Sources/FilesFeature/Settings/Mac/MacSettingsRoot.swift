#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let sidebarWidth: CGFloat = 272
    }

    struct MacSettingsShell<Sidebar: View, Detail: View>: View {
        @ViewBuilder let sidebar: () -> Sidebar
        @ViewBuilder let detail: () -> Detail

        var body: some View {
            HStack(spacing: .zero) {
                List(content: sidebar)
                    .listStyle(.sidebar)
                    .scrollContentBackground(.hidden)
                    .clipped()
                    .frame(width: Metrics.sidebarWidth)
                detail()
            }
            .containerBackground(Color.regularChrome, for: .window)
            .toolbarBackground(.hidden, for: .windowToolbar)
            .toolbar(removing: .title)
        }
    }

    /// The Mac Settings window, laid out like Xcode's and System Settings': a sidebar of
    /// categories, each opening its own pane. The admin pages follow as their own group, then
    /// the app's own info.
    struct MacSettingsRoot: View {
        @Bindable var store: StoreOf<SettingsFeature>
        @AppStorage(AppStorageKeys.macSettingsPane) private var selection: SettingsCategory = .appearance
        @State private var isShowingLicenses = false
        @State private var ownerAccountID: String?

        private var visibleSelection: SettingsCategory {
            store.user.isAdmin || !SettingsCategory.admin.contains(selection) ? selection : .appearance
        }

        var body: some View {
            MacSettingsShell {
                Section {
                    ForEach(SettingsCategory.everyone) { sidebarRow($0) }
                }
                if store.user.isAdmin {
                    Section(L10n.Settings.sectionAdmin) {
                        ForEach(SettingsCategory.admin) { sidebarRow($0) }
                    }
                }
                Section {
                    ForEach(SettingsCategory.app) { sidebarRow($0) }
                }
            } detail: {
                NavigationStack {
                    PaneCard(
                        title: visibleSelection.headerTitle,
                        subtitle: SettingsPaneBody.subtitle(in: store, for: visibleSelection)
                    ) {
                        SettingsPaneBody(store: store, category: visibleSelection) { isShowingLicenses = true }
                    } tools: {
                        RegularSettingsHeaderTools(store: store, category: visibleSelection)
                    }
                    .navigationTitle(visibleSelection.title)
                    .toolbar(removing: .title)
                    .navigationDestination(item: $store.scope(
                        state: \.offlineManage,
                        action: \.offlineManage
                    )) { manageStore in
                        RegularOfflineManagePane(store: manageStore)
                    }
                }
                .id(visibleSelection)
            }
            // A pane left behind (another category, or the window closed) is released, so coming
            // back loads it fresh: the Users list otherwise kept showing what it first loaded.
            .onChange(of: visibleSelection) { previous, _ in release(previous) }
            .onAppear { ownerAccountID = store.accountID }
            .onDisappear {
                guard store.accountID == ownerAccountID,
                      !(visibleSelection.adminPane.map(store.state.hasUnsavedChanges(in:)) ?? false) else { return }
                release(visibleSelection)
            }
            .macLicensesSheet(isPresented: $isShowingLicenses)
            .alert(
                L10n.EditShare.discardTitle,
                isPresented: Binding(get: { store.pendingSelection != nil }, set: {
                    if !$0 {
                        store.send(.pendingSelectionChanged(nil))
                    }
                }),
                presenting: store.pendingSelection
            ) { category in
                Button(L10n.EditShare.discard, role: .destructive) {
                    store.send(.pendingSelectionChanged(nil))
                    selection = category
                }
                Button(L10n.EditShare.keepEditing, role: .cancel) { store.send(.pendingSelectionChanged(nil)) }
            } message: { _ in
                Text(L10n.TextPreview.unsavedMessage)
            }
        }

        private func release(_ category: SettingsCategory) {
            if let pane = category.adminPane {
                store.send(.adminPaneLeft(pane))
            } else if category == .apiTokens, store.apiTokens != nil {
                store.send(.apiTokens(.dismiss))
            }
        }

        private func select(_ category: SettingsCategory) {
            guard category != visibleSelection else { return }
            if let pane = visibleSelection.adminPane, store.state.hasUnsavedChanges(in: pane) {
                store.send(.pendingSelectionChanged(category))
            } else {
                selection = category
            }
        }

        private func sidebarRow(_ category: SettingsCategory) -> some View {
            SidebarRow(
                title: category.title,
                icon: category.icon,
                isSelected: category == visibleSelection
            ) {
                select(category)
            }
            .macSettingsSidebarRow()
        }
    }

    #Preview("Settings window") {
        MacSettingsRoot(store: Store(initialState: .macPreview) { SettingsFeature() })
            .previewCanvas(.settingsWindow)
    }
#endif
