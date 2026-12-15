import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

/// Admin editor for chunked uploads, pushed from the Settings admin section. Mirrors the web
/// client's `SettingsUploads.vue`.
public struct UploadSettingsView: View {
    @Bindable var store: StoreOf<UploadSettingsFeature>

    public init(store: StoreOf<UploadSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        ServerSettingsPage(
            title: L10n.UploadSettings.navigationTitle,
            subtitle: L10n.UploadSettings.subtitle,
            unavailableMessage: L10n.UploadSettings.unavailable,
            form: store.form,
            onAppear: { store.send(.onAppear) }
        ) {
            Card {
                DSToggleRow(
                    title: L10n.UploadSettings.chunkedEnable,
                    subtitle: L10n.UploadSettings.chunkedEnableHelp,
                    icon: IconKit.upload,
                    isOn: $store.form.draft.isChunkedEnabled.sending(\.chunkedChanged)
                )
            }

            Card {
                VStack(alignment: .leading, spacing: ServerSettingsMetrics.rowSpacing) {
                    Stepper(
                        value: $store.chunkSizeMiB.sending(\.chunkSizeChanged),
                        in: UploadSettings.minChunkSizeMiB ... store.maxChunkSizeMiB
                    ) {
                        HStack {
                            Text(L10n.UploadSettings.chunkSize).type(.body2(.regular), style: .primaryOnSurface)
                            Spacer(minLength: ServerSettingsMetrics.rowSpacing)
                            Text(L10n.UploadSettings.chunkSizeValue(store.chunkSizeMiB))
                                .type(.body2(.semibold), style: .primaryOnSurface)
                                .monospacedDigit()
                                .rollingNumber(store.chunkSizeMiB)
                        }
                    }
                    Text(L10n.UploadSettings.chunkSizeHelp)
                        .type(.body3(.regular), style: .tertiary)
                }
            }
            .settingsDimmed(!store.form.draft.isChunkedEnabled)
            .disabled(!store.form.draft.isChunkedEnabled)

            Card {
                DSToggleRow(
                    title: L10n.UploadSettings.autoFallback,
                    subtitle: L10n.UploadSettings.autoFallbackHelp,
                    icon: IconKit.retry,
                    isOn: $store.form.draft.isChunkedAutoFallback.sending(\.autoFallbackChanged)
                )
            }

            DSSaveButton(
                L10n.UploadSettings.saveButton,
                isSaving: store.form.isSaving,
                isDirty: store.isDirty,
                isEnabled: store.isSaveEnabled
            ) {
                store.send(.saveButtonTapped)
            }
            .padding(.top, .space4)
            .formActionAlignment()
        }
    }
}

#Preview("Chunked") {
    let uploads = UploadSettings(isChunkedEnabled: true, chunkSizeBytes: 16 * UploadSettings.bytesPerMiB)
    return NavigationStack {
        UploadSettingsView(store: Store(initialState: {
            var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.loaded = uploads
            state.form.draft = uploads
            state.form.phase = .loaded
            return state
        }()) { UploadSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings(uploads: uploads) }
        })
    }
}

#Preview("Auto fallback, saving") {
    let uploads = UploadSettings(isChunkedAutoFallback: true)
    return NavigationStack {
        UploadSettingsView(store: Store(initialState: {
            var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.loaded = uploads
            state.form.draft = uploads
            state.form.phase = .loaded
            state.form.phase = .saving
            return state
        }()) { UploadSettingsFeature() })
    }
}

#Preview("Failed") {
    NavigationStack {
        UploadSettingsView(store: Store(initialState: {
            var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.phase = .failed(ServerSettingsPreview.errorMessage)
            return state
        }()) { UploadSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in throw FilesClientError.offline }
        })
    }
}

#Preview("Not an admin") {
    NavigationStack {
        UploadSettingsView(store: Store(initialState: {
            var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.phase = .unavailable
            return state
        }()) { UploadSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings() }
        })
    }
}
