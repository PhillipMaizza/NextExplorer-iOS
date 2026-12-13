#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import NXTSwiftUI
    import SwiftUI

    struct RegularSettingsRoot: View {
        @Bindable var store: StoreOf<SettingsFeature>
        @Environment(\.colorScheme) private var colorScheme

        var body: some View {
            NavigationStack(path: $store.categoryPath.sending(\.categoryPathChanged)) {
                categoryList
                    .safeAreaInset(edge: .top, spacing: .zero) {
                        PaneHeader(
                            title: L10n.Settings.navigationTitle,
                            inset: PaneInset.sectionHeader,
                            bottom: PaneInset.listGap
                        )
                        .background(Color.regularCard)
                    }
                    .paneContentInset()
                    .navigationDestination(for: SettingsCategory.self) { category in
                        detail(category)
                    }
                    .toolbar(.hidden, for: .navigationBar)
            }
            .onChange(of: store.categoryPath) { previous, current in
                guard current.count < previous.count, let left = previous.last else { return }
                store.send(.categoryLeft(left))
            }
            .alert(
                L10n.EditShare.discardTitle,
                isPresented: promptShown(.discardChanges)
            ) {
                Button(L10n.EditShare.discard, role: .destructive) { store.send(.categoryPathChanged([])) }
                Button(L10n.EditShare.keepEditing, role: .cancel) {}
            } message: {
                Text(L10n.TextPreview.unsavedMessage)
            }
        }

        private var categoryList: some View {
            DSGroupedList {
                Section {
                    ForEach(SettingsCategory.visibleToEveryone(isAdmin: store.user.isAdmin)) { row($0) }
                }
                .listRowBackground(colorScheme.cardFill)
                if store.user.isAdmin {
                    Section {
                        ForEach(SettingsCategory.admin) { row($0) }
                    } header: {
                        DSFieldLabel(L10n.Settings.sectionAdmin)
                    }
                    .listRowBackground(colorScheme.cardFill)
                }
                Section {
                    ForEach(SettingsCategory.app) { row($0) }
                }
                .listRowBackground(colorScheme.cardFill)
            }
            .scrollContentBackground(.hidden)
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.categoryList)
            .environment(\.isSettingsSubpage, true)
        }

        private func row(_ category: SettingsCategory) -> some View {
            let note = store.serverInfo.serverNote(for: category)
            return DSNavigationRow(
                title: category.title,
                icon: category.icon,
                accessory: note.map { .detail($0) } ?? .chevron
            ) {
                store.send(.categoryPathChanged([category]))
            }
            .disabled(note != nil)
            .overlay(alignment: .trailing) {
                if store.serverInfo.showsOlderServerDot(on: category) {
                    NewFilesDot()
                        .padding(.trailing, .space40)
                        .accessibilityHidden(true)
                }
            }
        }

        private func promptShown(_ prompt: SettingsFeature.State.Prompt) -> Binding<Bool> {
            .shown(store.prompt == prompt, onDismiss: { store.send(.promptDismissed(prompt)) })
        }

        private func hasUnsavedChanges(in category: SettingsCategory) -> Bool {
            store.state.hasUnsavedChanges(inCategory: category)
        }

        private func goBack(from category: SettingsCategory) {
            if hasUnsavedChanges(in: category) {
                store.send(.discardPromptRequested)
            } else {
                store.send(.categoryPathChanged([]))
            }
        }

        private func detail(_ category: SettingsCategory) -> some View {
            PadPushedPage(
                title: category.title,
                subtitle: SettingsPaneBody.subtitle(in: store, for: category),
                canGoBack: { !hasUnsavedChanges(in: category) },
                onBack: { goBack(from: category) },
                onBlocked: { store.send(.discardPromptRequested) }
            ) {
                RegularSettingsHeaderTools(
                    tools: store.state.headerTools(for: category),
                    onAddAccount: { store.send(.account(.addAccountButtonTapped(on: $0))) },
                    onTap: { store.send($0) }
                )
            } content: {
                SettingsPaneBody(store: store, category: category) { store.send(.licensesButtonTapped) }
            }
            .navigationDestination(isPresented: promptShown(.licenses)) { LicensesView() }
            .navigationDestination(item: $store.scope(
                state: \.offline.offlineManage,
                action: \.offline.offlineManage
            )) { manageStore in
                RegularOfflineManagePane(store: manageStore)
            }
        }
    }

    #Preview("Landscape") {
        RegularSettingsRoot(store: Store(initialState: SettingsFeature.State.preview) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient = .previewValue
        })
        .regularChromeBackground()
        .regularPalette()
        .forcingRegularScreen()
        .frame(width: 900, height: 700)
    }
#endif
