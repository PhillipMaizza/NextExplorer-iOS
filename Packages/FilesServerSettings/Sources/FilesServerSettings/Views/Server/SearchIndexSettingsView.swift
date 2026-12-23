import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

/// Admin editor for the search index switch and its excluded folders, pushed from the Settings
/// admin section. Mirrors the web client's `SettingsSearchIndex.vue`.
public struct SearchIndexSettingsView: View {
    @Bindable var store: StoreOf<SearchIndexSettingsFeature>

    public init(store: StoreOf<SearchIndexSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        ServerSettingsPage(
            title: L10n.SearchIndexSettings.navigationTitle,
            subtitle: L10n.SearchIndexSettings.subtitle,
            unavailableMessage: L10n.SearchIndexSettings.unavailable,
            form: store.state,
            onAppear: { store.send(.onAppear) }
        ) {
            Card {
                DSToggleRow(
                    title: L10n.SearchIndexSettings.running,
                    subtitle: L10n.SearchIndexSettings.runningHelp,
                    icon: IconKit.search,
                    isOn: $store.choice.sending(\.choiceChanged)
                )
                .disabled(store.isChoiceLocked)
                if let lockedBy = store.lockedBy {
                    Text(L10n.SearchIndexSettings.locked(lockedBy))
                        .type(.body3(.regular), style: .tertiary)
                }
            }

            if store.loaded != nil, !store.choice {
                FeatureOffNotice(setting: "SEARCH_INDEX=true", isSwitchable: store.lockedBy == nil)
            }

            ExcludedPathsEditor(
                environmentTitle: L10n.SearchIndexSettings.environment,
                additionalTitle: L10n.SearchIndexSettings.additional,
                emptyTitle: L10n.SearchIndexSettings.none,
                placeholder: L10n.SearchIndexSettings.placeholder,
                addTitle: L10n.SearchIndexSettings.addButton,
                environmentPaths: store.environmentPaths,
                displayedPaths: store.displayedPaths,
                checkedPaths: store.draftPaths,
                newPath: $store.newPath.sending(\.newPathChanged),
                isEnabled: store.choice,
                onAdd: { store.send(.addPathButtonTapped) },
                onToggle: { store.send(.pathToggled($0)) }
            )
        }
        .settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.SearchIndexSettings.saveButton,
            discardTitle: L10n.SearchIndexSettings.discardButton,
            isSaving: store.isSaving,
            isSaveEnabled: store.isSaveEnabled,
            isDirty: store.isDirty,
            errorMessage: store.errorMessage,
            onSave: { store.send(.saveButtonTapped) },
            onDiscard: { store.send(.discardButtonTapped) }
        ))
    }
}

#Preview("On, with folders") {
    let value = SearchIndexSettings(
        isEnabled: true,
        excluded: ExcludedPaths(
            paths: [SampleName.backups, SampleName.tmpCache],
            environmentPaths: [SampleName.nodeModules]
        )
    )
    return NavigationStack {
        SearchIndexSettingsView(store: Store(initialState: {
            var state = SearchIndexSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.loaded = value
            state.draftPaths = value.excluded.paths
            state.phase = .loaded
            return state
        }()) { SearchIndexSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings(searchIndex: value) }
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isSearchIndexEnabled: true) }
        })
    }
}

#Preview("Off") {
    let value = SearchIndexSettings(isEnabled: false, excluded: ExcludedPaths(paths: [SampleName.backups]))
    return NavigationStack {
        SearchIndexSettingsView(store: Store(initialState: {
            var state = SearchIndexSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.loaded = value
            state.draftPaths = value.excluded.paths
            state.phase = .loaded
            return state
        }()) { SearchIndexSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings(searchIndex: value) }
            $0.filesClient.serverFeatures = { _ in ServerFeatures(isSearchIndexEnabled: false) }
        })
    }
}

#Preview("Failed") {
    NavigationStack {
        SearchIndexSettingsView(store: Store(initialState: {
            var state = SearchIndexSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.phase = .failed(ServerSettingsPreview.errorMessage)
            return state
        }()) { SearchIndexSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in throw FilesClientError.offline }
        })
    }
}

#Preview("Not an admin") {
    NavigationStack {
        SearchIndexSettingsView(store: Store(initialState: {
            var state = SearchIndexSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.phase = .unavailable
            return state
        }()) { SearchIndexSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings() }
        })
    }
}
