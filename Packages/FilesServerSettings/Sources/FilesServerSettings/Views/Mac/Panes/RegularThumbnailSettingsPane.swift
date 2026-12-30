import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let qualityRowHeight: CGFloat = .size64
    static let qualityValueWidth: CGFloat = .size32
}

public struct RegularThumbnailSettingsPane: View {
    @Bindable var store: StoreOf<ThumbnailSettingsFeature>

    public init(store: StoreOf<ThumbnailSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.form.isUnavailable,
            unavailableMessage: L10n.ThumbnailSettings.unavailable,
            failureMessage: store.form.phase.errorMessage,
            isLoadingFirstTime: store.form.isLoadingFirstTime,
            onAppear: { store.send(.onAppear) }
        ) {
            settingsGroup
        }
        .disabled(store.form.isSaving)
    }

    private var settingsGroup: some View {
        FormGroup {
            RegularSwitchRow(
                L10n.ThumbnailSettings.enable,
                help: L10n.ThumbnailSettings.enableHelp,
                isOn: $store.form.draft.isEnabled.sending(\.enabledChanged)
            )
            numberRows
                .disabled(!store.form.draft.isEnabled)
        }
    }

    @ViewBuilder
    private var numberRows: some View {
        qualityRow
        RegularStepperRow(
            L10n.ThumbnailSettings.maxDimension,
            help: L10n.ThumbnailSettings.maxDimensionHelp,
            value: store.form.draft.size,
            range: ThumbnailSettings.sizeRange,
            step: ThumbnailSettings.sizeStep,
            unit: .pixels
        ) { store.send(.sizeChanged($0)) }
        RegularStepperRow(
            L10n.ThumbnailSettings.concurrency,
            help: L10n.ThumbnailSettings.concurrencyHelp,
            value: store.form.draft.concurrency,
            range: ThumbnailSettings.concurrencyRange,
            step: ThumbnailSettings.concurrencyStep
        ) { store.send(.concurrencyChanged($0)) }
    }

    private var qualityRow: some View {
        #if os(iOS)
            RegularStepperRow(
                L10n.ThumbnailSettings.quality,
                help: L10n.ThumbnailSettings.qualityHelp,
                value: store.form.draft.quality,
                range: ThumbnailSettings.qualityRange,
                step: ThumbnailSettings.qualityStep
            ) { store.send(.qualityChanged($0)) }
        #else
            FormRow {
                FormRowTitle(
                    title: L10n.ThumbnailSettings.quality,
                    subtitle: L10n.ThumbnailSettings.qualityHelp
                )
            } control: {
                HStack(spacing: .space12) {
                    RegularSlider(
                        label: L10n.ThumbnailSettings.quality,
                        value: store.form.draft.quality,
                        range: ThumbnailSettings.qualityRange,
                        step: ThumbnailSettings.qualityStep
                    ) {
                        store.send(.qualityChanged($0))
                    }
                    Text(store.form.draft.quality, format: .number)
                        .type(.body2(.regular), style: .secondary)
                        .monospacedDigit()
                        .frame(width: Metrics.qualityValueWidth, alignment: .trailing)
                }
            }
            .frame(minHeight: Metrics.qualityRowHeight)
        #endif
    }
}

#Preview("Thumbnails") {
    var state = ThumbnailSettingsFeature
        .State(serverURL: ServerSettingsPreview.serverURL)
    state.form.loaded = ThumbnailSettings()
    state.form.draft = ThumbnailSettings()
    state.form.phase = .loaded
    return RegularThumbnailSettingsPane(store: Store(initialState: state) { ThumbnailSettingsFeature() })
        .previewCanvas(.settingsWindow)
}
