#if os(macOS)
    import ComposableArchitecture
    import DesignSystem
    import FilesSupport
    import Localization
    import NXTSwiftUI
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

        private var visibleSelection: SettingsCategory {
            store.visibleMacCategory
        }

        var body: some View {
            MacSettingsShell {
                Section {
                    ForEach(SettingsCategory.visibleToEveryone(isAdmin: store.user.isAdmin)) { sidebarRow($0) }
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
                        SettingsPaneBody(store: store, category: visibleSelection) { store.send(.licensesButtonTapped) }
                    } tools: {
                        RegularSettingsHeaderTools(
                            tools: store.state.headerTools(for: visibleSelection),
                            onAddAccount: { store.send(.account(.addAccountButtonTapped(on: $0))) },
                            onTap: { store.send($0) }
                        )
                    }
                    .navigationTitle(visibleSelection.title)
                    .toolbar(removing: .title)
                    .navigationDestination(item: $store.scope(
                        state: \.offline.offlineManage,
                        action: \.offline.offlineManage
                    )) { manageStore in
                        RegularOfflineManagePane(store: manageStore)
                    }
                }
                .id(visibleSelection)
            }
            .onChange(of: visibleSelection) { previous, _ in store.send(.categoryLeft(previous)) }
            .onAppear { store.send(.macWindowAppeared) }
            .onDisappear { store.send(.macWindowDisappeared) }
            .macLicensesSheet(isPresented: .shown(
                store.prompt == .licenses,
                onDismiss: { store.send(.promptDismissed(.licenses)) }
            ))
            .alert(
                L10n.EditShare.discardTitle,
                isPresented: .shown(
                    store.pendingSelection != nil,
                    onDismiss: { store.send(.selectionDiscardCancelled) }
                ),
                presenting: store.pendingSelection
            ) { _ in
                Button(L10n.EditShare.discard, role: .destructive) { store.send(.selectionDiscardConfirmed) }
                Button(L10n.EditShare.keepEditing, role: .cancel) { store.send(.selectionDiscardCancelled) }
            } message: { _ in
                Text(L10n.TextPreview.unsavedMessage)
            }
        }

        private func sidebarRow(_ category: SettingsCategory) -> some View {
            let info = store.serverInfo
            return SidebarRow(
                title: category.title,
                icon: category.icon,
                isSelected: category == visibleSelection,
                hasDot: info.showsOlderServerDot(on: category),
                action: { store.send(.macCategorySelected(category)) },
                trailing: {
                    if let note = info.shortServerNote(for: category) {
                        Text(note).type(.body3(.regular), style: .secondary).lineLimit(1)
                    }
                }
            )
            .disabled(info.serverNote(for: category) != nil)
            .help(info.serverNote(for: category) ?? "")
            .macSettingsSidebarRow()
        }
    }

    #Preview("Settings window") {
        MacSettingsRoot(store: Store(initialState: .preview) { SettingsFeature() })
            .previewCanvas(.settingsWindow)
    }
#endif
