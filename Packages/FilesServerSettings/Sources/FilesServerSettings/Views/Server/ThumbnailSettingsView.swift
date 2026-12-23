import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

private enum Metrics {
    static let rowSpacing: CGFloat = .space8
    static let rowIconSpacing: CGFloat = .space12
    static let rowIconSize: CGFloat = .size20
}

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
            errorMessage: store.form.errorMessage,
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
                numericRow(
                    NumericOption(
                        title: L10n.ThumbnailSettings.quality,
                        footer: L10n.ThumbnailSettings.qualityHelp,
                        icon: IconKit.sparkle,
                        unit: nil,
                        range: ThumbnailSettings.qualityRange,
                        step: ThumbnailSettings.qualityStep
                    ),
                    value: store.form.draft.quality,
                    onChange: { store.send(.qualityChanged($0)) }
                )
                Divider()
                numericRow(
                    NumericOption(
                        title: L10n.ThumbnailSettings.maxDimension,
                        footer: L10n.ThumbnailSettings.maxDimensionHelp,
                        icon: IconKit.resize,
                        unit: "px",
                        range: ThumbnailSettings.sizeRange,
                        step: ThumbnailSettings.sizeStep
                    ),
                    value: store.form.draft.size,
                    onChange: { store.send(.sizeChanged($0)) }
                )
                Divider()
                numericRow(
                    NumericOption(
                        title: L10n.ThumbnailSettings.concurrency,
                        footer: L10n.ThumbnailSettings.concurrencyHelp,
                        icon: IconKit.speed,
                        unit: nil,
                        range: ThumbnailSettings.concurrencyRange,
                        step: ThumbnailSettings.concurrencyStep
                    ),
                    value: store.form.draft.concurrency,
                    onChange: { store.send(.concurrencyChanged($0)) }
                )
            }
            .settingsDimmed(!store.form.draft.isEnabled)
            .disabled(!store.form.draft.isEnabled)
        }
    }

    private struct NumericOption {
        let title: String
        let footer: String
        let icon: Image
        let unit: String?
        let range: ClosedRange<Int>
        let step: Int
    }

    private func numericRow(
        _ option: NumericOption,
        value: Int,
        onChange: @escaping @MainActor (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
            LargeTextStepper(
                value: .forwarding(value, to: onChange),
                range: option.range,
                step: option.step
            ) {
                HStack(spacing: Metrics.rowIconSpacing) {
                    option.icon
                        .resizable().scaledToFit()
                        .foregroundStyle(Color.secondaryDS)
                        .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                    Text(option.title).type(.body2(.regular), style: .primaryOnSurface)
                    Spacer(minLength: Metrics.rowIconSpacing)
                    Text(option.unit.map { "\(value) \($0)" } ?? "\(value)")
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .monospacedDigit()
                        .rollingNumber(value)
                }
            }
            Text(option.footer)
                .type(.body3(.regular), style: .secondary)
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
        state.form.errorMessage = error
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
