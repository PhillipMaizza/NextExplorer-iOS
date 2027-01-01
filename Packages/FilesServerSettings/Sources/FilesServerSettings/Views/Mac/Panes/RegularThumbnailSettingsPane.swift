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
        FormPage {
            if store.form.isUnavailable {
                DSNote(L10n.ThumbnailSettings.unavailable, kind: .info)
            } else if store.form.isLoadingFirstTime {
                DSSpinner(size: .small)
                    .frame(maxWidth: .infinity)
            } else {
                settingsGroup
                if let error = store.form.errorMessage ?? store.form.phase.errorMessage {
                    DSNote(error, kind: .error)
                }
            }
        }
        .disabled(store.form.isSaving)
        .onAppear { store.send(.onAppear) }
    }

    private var settingsGroup: some View {
        FormGroup {
            RegularSwitchRow(
                L10n.ThumbnailSettings.enable,
                help: L10n.ThumbnailSettings.enableHelp,
                isOn: $store.form.draft.isEnabled.sending(\.enabledChanged)
            )
            Group {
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
                RegularStepperRow(
                    L10n.ThumbnailSettings.maxDimension,
                    help: L10n.ThumbnailSettings.maxDimensionHelp,
                    value: store.form.draft.size,
                    range: ThumbnailSettings.sizeRange,
                    step: ThumbnailSettings.sizeStep
                ) { store.send(.sizeChanged($0)) }
                RegularStepperRow(
                    L10n.ThumbnailSettings.concurrency,
                    help: L10n.ThumbnailSettings.concurrencyHelp,
                    value: store.form.draft.concurrency,
                    range: ThumbnailSettings.concurrencyRange,
                    step: ThumbnailSettings.concurrencyStep
                ) { store.send(.concurrencyChanged($0)) }
            }
            .disabled(!store.form.draft.isEnabled)
        }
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
