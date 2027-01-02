import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// Admin only editor for the server's thumbnail generation config, pushed from the Settings
/// admin section. Mirrors the web client's `SettingsFilesThumbnails.vue`.
public struct ThumbnailSettingsView: View {
    @Bindable var store: StoreOf<ThumbnailSettingsFeature>

    public init(store: StoreOf<ThumbnailSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        ServerSettingsPage(
            title: L10n.ThumbnailSettings.navigationTitle,
            subtitle: L10n.ThumbnailSettings.subtitle,
            unavailableMessage: L10n.ThumbnailSettings.unavailable,
            form: store.form,
            onAppear: { store.send(.onAppear) }
        ) {
            formCard
        }
        .settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.ThumbnailSettings.saveButton,
            isSaving: store.form.isSaving,
            isSaveEnabled: store.isSaveEnabled,
            isDirty: store.isDirty,
            failure: store.form.failure,
            onSave: { store.send(.saveButtonTapped) },
            onDiscard: { store.send(.discardButtonTapped) }
        ))
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
            Card {
                DSToggleRow(
                    title: L10n.ThumbnailSettings.enable,
                    subtitle: L10n.ThumbnailSettings.enableHelp,
                    icon: IconKit.photo,
                    isOn: $store.form.draft.isEnabled.sending(\.enabledChanged)
                )
            }

            Card {
                SettingsNumberRow(
                    title: L10n.ThumbnailSettings.quality,
                    footer: L10n.ThumbnailSettings.qualityHelp,
                    icon: IconKit.sparkle,
                    range: ThumbnailSettings.qualityRange,
                    step: ThumbnailSettings.qualityStep,
                    value: store.form.draft.quality
                ) { store.send(.qualityChanged($0)) }
                Divider()
                SettingsNumberRow(
                    title: L10n.ThumbnailSettings.maxDimension,
                    footer: L10n.ThumbnailSettings.maxDimensionHelp,
                    icon: IconKit.resize,
                    unit: .pixels,
                    range: ThumbnailSettings.sizeRange,
                    step: ThumbnailSettings.sizeStep,
                    value: store.form.draft.size
                ) { store.send(.sizeChanged($0)) }
                Divider()
                SettingsNumberRow(
                    title: L10n.ThumbnailSettings.concurrency,
                    footer: L10n.ThumbnailSettings.concurrencyHelp,
                    icon: IconKit.speed,
                    range: ThumbnailSettings.concurrencyRange,
                    step: ThumbnailSettings.concurrencyStep,
                    value: store.form.draft.concurrency
                ) { store.send(.concurrencyChanged($0)) }
            }
            .dsDimmed(!store.form.draft.isEnabled)
            .disabled(!store.form.draft.isEnabled)
        }
    }
}

private extension ThumbnailSettingsFeature.State {
    static func preview(
        loaded: ThumbnailSettings? = ThumbnailSettings(),
        isLoading: Bool = false,
        error: String? = nil,
        unavailable: Bool = false
    ) -> Self {
        var state = ThumbnailSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
        state.form.loaded = loaded
        state.form.draft = loaded ?? ThumbnailSettings()
        state.form.phase = isLoading ? .loading : (unavailable ? .unavailable : (loaded != nil ? .loaded : .idle))
        state.form.failure = error.map(SettingsFailure.save)
        return state
    }
}

#Preview("Loaded") {
    NavigationStack {
        ThumbnailSettingsView(
            store: Store(initialState: .preview()) { ThumbnailSettingsFeature() }
        )
    }
}

#Preview("Disabled") {
    NavigationStack {
        ThumbnailSettingsView(
            store: Store(initialState: .preview(loaded: ThumbnailSettings(isEnabled: false))) {
                ThumbnailSettingsFeature()
            }
        )
    }
}

#Preview("Not an admin") {
    NavigationStack {
        ThumbnailSettingsView(
            store: Store(initialState: .preview(loaded: nil, unavailable: true)) {
                ThumbnailSettingsFeature()
            }
        )
    }
}
