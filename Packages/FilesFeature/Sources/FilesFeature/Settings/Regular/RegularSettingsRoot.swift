#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct RegularSettingsRoot: View {
        @Bindable var store: StoreOf<SettingsFeature>
        @State private var path: [SettingsCategory] = []
        @State private var presented: Presented?

        private enum Presented {
            case discardPrompt
            case licenses
        }

        var body: some View {
            NavigationStack(path: $path) {
                categoryList
                    .safeAreaInset(edge: .top, spacing: .zero) {
                        PaneHeader(
                            title: L10n.Settings.navigationTitle,
                            inset: PaneInset.sectionHeader,
                            bottom: PaneInset.listGap
                        )
                        .background(Color.macCard)
                    }
                    .paneContentInset()
                    .navigationDestination(for: SettingsCategory.self) { category in
                        detail(category)
                    }
                    .toolbar(.hidden, for: .navigationBar)
            }
            .onChange(of: path) { previous, current in
                guard current.count < previous.count, let left = previous.last else { return }
                release(left)
            }
            .alert(
                L10n.EditShare.discardTitle,
                isPresented: isPresenting(.discardPrompt)
            ) {
                Button(L10n.EditShare.discard, role: .destructive) { path.removeAll() }
                Button(L10n.EditShare.keepEditing, role: .cancel) {}
            } message: {
                Text(L10n.TextPreview.unsavedMessage)
            }
        }

        private var categoryList: some View {
            DSGroupedList {
                Section {
                    ForEach(SettingsCategory.everyone) { row($0) }
                }
                .listRowBackground(Color.backgroundSecondary)
                if store.user.isAdmin {
                    Section {
                        ForEach(SettingsCategory.admin) { row($0) }
                    } header: {
                        DSFieldLabel(L10n.Settings.sectionAdmin)
                    }
                    .listRowBackground(Color.backgroundSecondary)
                }
                Section {
                    ForEach(SettingsCategory.app) { row($0) }
                }
                .listRowBackground(Color.backgroundSecondary)
            }
            .scrollContentBackground(.hidden)
            .environment(\.isSettingsSubpage, true)
        }

        private func row(_ category: SettingsCategory) -> some View {
            DSNavigationRow(title: category.title, icon: category.icon) {
                path = [category]
            }
        }

        private func release(_ category: SettingsCategory) {
            if let pane = category.adminPane {
                store.send(.adminPaneLeft(pane))
            } else if category == .apiTokens, store.apiTokens != nil {
                store.send(.apiTokens(.dismiss))
            }
        }

        private func isPresenting(_ kind: Presented) -> Binding<Bool> {
            Binding(
                get: { presented == kind },
                set: { isShown in
                    if !isShown, presented == kind {
                        presented = nil
                    }
                }
            )
        }

        private func hasUnsavedChanges(in category: SettingsCategory) -> Bool {
            category.adminPane.map(store.state.hasUnsavedChanges(in:)) ?? false
        }

        private func goBack(from category: SettingsCategory) {
            if hasUnsavedChanges(in: category) {
                presented = .discardPrompt
            } else {
                path.removeAll()
            }
        }

        private func detail(_ category: SettingsCategory) -> some View {
            PadPushedPage(
                title: category.title,
                subtitle: SettingsPaneBody.subtitle(in: store, for: category),
                canGoBack: { !hasUnsavedChanges(in: category) },
                onBack: { goBack(from: category) },
                onBlocked: { presented = .discardPrompt }
            ) {
                MacSettingsHeaderTools(store: store, category: category)
            } content: {
                SettingsPaneBody(store: store, category: category) { presented = .licenses }
            }
            .navigationDestination(isPresented: isPresenting(.licenses)) { LicensesView() }
            .navigationDestination(item: $store.scope(state: \.offlineManage, action: \.offlineManage)) { manageStore in
                MacOfflineManagePane(store: manageStore)
            }
        }
    }

    #Preview("Landscape") {
        RegularSettingsRoot(store: Store(initialState: SettingsFeature.State.preview) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient = .previewValue
        })
        .macChromeBackground()
        .macPalette()
        .environment(\.isRegularLayout, true)
        .frame(width: 900, height: 700)
    }
#endif
