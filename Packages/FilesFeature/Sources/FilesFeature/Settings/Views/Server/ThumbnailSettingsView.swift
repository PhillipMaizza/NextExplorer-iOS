import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let contentSpacing: CGFloat = ServerSettingsMetrics.contentSpacing
    static let horizontalPadding: CGFloat = .space16
    static let rowSpacing: CGFloat = .space8
    static let rowIconSpacing: CGFloat = .space12
    static let rowIconSize: CGFloat = .iconSmall
    static let sizeStep = 8
    static let qualityStep = 5
    static let concurrencyStep = 1
}

/// Admin only editor for the server's thumbnail generation config, pushed from the Settings
/// admin section. Mirrors the web client's `SettingsFilesThumbnails.vue`.
struct ThumbnailSettingsView: View {
    @Bindable var store: StoreOf<ThumbnailSettingsFeature>

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                Text(L10n.ThumbnailSettings.subtitle)
                    .type(.body3(.regular), style: .secondary)

                if store.isUnavailable {
                    DSNote(L10n.ThumbnailSettings.unavailable, kind: .error)
                } else {
                    formCard

                    if let error = store.errorMessage ?? store.phase.errorMessage {
                        DSNote(error, kind: .error)
                    }

                    DSButton(L10n.ThumbnailSettings.saveButton, style: .primary, isLoading: store.isSaving) {
                        store.send(.saveTapped)
                    }
                    .disabled(!store.isSaveEnabled)
                    .padding(.top, .space4)
                    .formActionAlignment()
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.contentSpacing)
        }
        .backgroundGradient()
        .navigationTitle(L10n.ThumbnailSettings.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if store.phase == .loading, store.loaded == nil, !store.isUnavailable {
                DSSpinner()
            }
        }
        .onAppear { store.send(.onAppear) }
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            Card {
                DSToggleRow(
                    title: L10n.ThumbnailSettings.enable,
                    subtitle: L10n.ThumbnailSettings.enableHelp,
                    icon: IconKit.photo,
                    isOn: $store.draft.isEnabled.sending(\.enabledChanged)
                )
            }

            VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                numericSection(
                    NumericOption(
                        title: L10n.ThumbnailSettings.quality,
                        footer: L10n.ThumbnailSettings.qualityHelp,
                        icon: IconKit.sparkle,
                        unit: nil,
                        range: ThumbnailSettings.qualityRange,
                        step: Metrics.qualityStep
                    ),
                    value: store.draft.quality,
                    onChange: { store.send(.qualityChanged($0)) }
                )
                numericSection(
                    NumericOption(
                        title: L10n.ThumbnailSettings.maxDimension,
                        footer: L10n.ThumbnailSettings.maxDimensionHelp,
                        icon: IconKit.resize,
                        unit: "px",
                        range: ThumbnailSettings.sizeRange,
                        step: Metrics.sizeStep
                    ),
                    value: store.draft.size,
                    onChange: { store.send(.sizeChanged($0)) }
                )
                numericSection(
                    NumericOption(
                        title: L10n.ThumbnailSettings.concurrency,
                        footer: L10n.ThumbnailSettings.concurrencyHelp,
                        icon: IconKit.speed,
                        unit: nil,
                        range: ThumbnailSettings.concurrencyRange,
                        step: Metrics.concurrencyStep
                    ),
                    value: store.draft.concurrency,
                    onChange: { store.send(.concurrencyChanged($0)) }
                )
            }
            .settingsDimmed(!store.draft.isEnabled)
            .disabled(!store.draft.isEnabled)
        }
    }

    /// One numeric option laid out as a grouped section: a card whose first line holds the icon,
    /// the option name, the value and the stepper, with the help text on its own line below the
    /// whole stepper.
    private struct NumericOption {
        let title: String
        let footer: String
        let icon: Image
        let unit: String?
        let range: ClosedRange<Int>
        let step: Int
    }

    private func numericSection(_ option: NumericOption, value: Int, onChange: @escaping (Int) -> Void) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
                Stepper(
                    value: Binding(get: { value }, set: { onChange($0) }),
                    in: option.range,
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
                    }
                }
                Text(option.footer)
                    .type(.body3(.regular), style: .tertiary)
                    .padding(.leading, Metrics.rowIconSize + Metrics.rowIconSpacing)
            }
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
        state.loaded = loaded
        state.draft = loaded ?? ThumbnailSettings()
        state.phase = isLoading ? .loading : (loaded != nil || unavailable ? .loaded : .idle)
        state.errorMessage = error
        state.isUnavailable = unavailable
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
