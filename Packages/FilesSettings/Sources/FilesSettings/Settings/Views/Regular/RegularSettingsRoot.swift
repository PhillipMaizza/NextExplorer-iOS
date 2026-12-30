#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesServerSettings
    import FilesSupport
    import Localization
    import NXTSwiftUI
    import SwiftUI

    private enum SearchMetrics {
        static let minWidth: CGFloat = 160
        static let maxWidth: CGFloat = 360
    }

    enum RegularSettingsGroup: CaseIterable {
        case accounts
        case security
        case app
        case files
        case administration

        static func visible(isAdmin: Bool) -> [Self] {
            allCases.filter { $0 != .administration || isAdmin }
        }

        var title: String {
            switch self {
            case .accounts: L10n.Settings.sectionAccounts
            case .security: L10n.Settings.sectionSecurity
            case .app: SettingsMenuGroup.app.title
            case .files: SettingsMenuGroup.files.title
            case .administration: SettingsMenuGroup.administration.title
            }
        }

        var categories: [SettingsCategory] {
            switch self {
            case .accounts: [.accounts, .serverInfo]
            case .security: [.apiTokens]
            case .app: [.appearance]
            case .files: [.files, .folders, .storage]
            case .administration: SettingsCategory.admin
            }
        }
    }

    struct RegularSettingsRoot: View {
        @Bindable var store: StoreOf<SettingsFeature>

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
                    .navigationDestination(isPresented: promptShown(.licenses)) {
                        RegularLicensesPage { store.send(.promptDismissed(.licenses)) }
                    }
                    .navigationTitle("")
                    .navigationBarTitleDisplayMode(.inline)
                    .reservingToolbarHeight()
                    .transferRingToolbar()
            }
            .onChange(of: store.categoryPath) { previous, current in
                guard current.count < previous.count, let left = previous.last else { return }
                store.send(.categoryLeft(left))
            }
            .dsAlert(isPresented: promptShown(.discardChanges)) {
                let category = store.categoryPath.last
                return .unsavedChanges(
                    canSave: category.flatMap { store.state.saveButton(for: $0) }?.isEnabled == true,
                    onSave: {
                        if let category {
                            store.send(.leaveSaveConfirmed(category))
                        }
                    },
                    onDiscard: { store.send(.categoryPathChanged([])) },
                    onCancel: { store.send(.promptDismissed(.discardChanges)) }
                )
            }
        }

        private var categoryList: some View {
            DSGroupedList {
                ForEach(RegularSettingsGroup.visible(isAdmin: store.user.isAdmin), id: \.self) { group in
                    Section {
                        ForEach(group.categories) { row($0) }
                    } header: {
                        SettingsSectionHeader(group.title)
                    }
                    .settingsRowBackground()
                }
                SupportSettingsSection(filter: SettingsSearchFilter(query: ""))
                LegalSettingsSection(filter: SettingsSearchFilter(query: "")) {
                    DSNavigationRow(title: SettingsMenuEntry.licenses.title, icon: SettingsMenuEntry.licenses.icon) {
                        store.send(.licensesButtonTapped)
                    }
                }
                SettingsSignOutSection(store: store)
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.horizontal, PaneInset.sectionHeader, for: .scrollContent)
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.categoryList)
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

        @ViewBuilder
        private func headerSearch(_ category: SettingsCategory) -> some View {
            if category == .activity,
               let activity = store.scope(state: \.admin.activityLog, action: \.admin.activityLog.presented),
               !activity.isUnavailable, activity.phase.errorMessage == nil
            {
                RegularActivityLogSearch(store: activity)
            } else if category == .versions,
                      let versions = store.scope(
                          state: \.admin.versionedFiles,
                          action: \.admin.versionedFiles.presented
                      ),
                      !versions.isNoAccess, versions.phase.errorMessage == nil
            {
                RegularVersionedFilesSearch(store: versions)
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
                headerSearch(category)
                    .frame(minWidth: SearchMetrics.minWidth, maxWidth: SearchMetrics.maxWidth)
                RegularSettingsHeaderTools(
                    tools: store.state.headerTools(for: category),
                    onAddAccount: { store.send(.account(.addAccountButtonTapped(on: $0))) },
                    onTap: { store.send($0) }
                )
                .fixedSize(horizontal: true, vertical: false)
            } content: {
                SettingsPaneBody(store: store, category: category) { store.send(.licensesButtonTapped) }
            }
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
