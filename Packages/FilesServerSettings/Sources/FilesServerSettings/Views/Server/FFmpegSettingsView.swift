import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

/// Admin editor for the `ffmpeg` and `ffprobe` paths, pushed from the Settings admin section.
/// Mirrors the web client's `SettingsFfmpeg.vue`.
public struct FFmpegSettingsView: View {
    @Bindable var store: StoreOf<FFmpegSettingsFeature>

    public init(store: StoreOf<FFmpegSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        ServerSettingsPage(
            title: L10n.FfmpegSettings.navigationTitle,
            subtitle: L10n.FfmpegSettings.subtitle,
            unavailableMessage: L10n.FfmpegSettings.unavailable,
            form: store.form,
            onAppear: { store.send(.onAppear) }
        ) {
            Card {
                Text(L10n.FfmpegSettings.containerPathHelp)
                    .type(.body3(.regular), style: .secondary)
                VStack(alignment: .leading, spacing: .space24) {
                    pathField(
                        title: L10n.FfmpegSettings.ffmpegPath,
                        placeholder: L10n.FfmpegSettings.ffmpegPlaceholder,
                        text: $store.form.draft.ffmpegPath.sending(\.ffmpegPathChanged)
                    )
                    pathField(
                        title: L10n.FfmpegSettings.ffprobePath,
                        placeholder: L10n.FfmpegSettings.ffprobePlaceholder,
                        text: $store.form.draft.ffprobePath.sending(\.ffprobePathChanged)
                    )
                }
                if !store.isValid {
                    DSNote(L10n.FfmpegSettings.invalid, kind: .error)
                }
                Text(L10n.FfmpegSettings.defaultHelp)
                    .type(.body3(.regular), style: .tertiary)
            }

            DSSaveButton(
                L10n.FfmpegSettings.saveButton,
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

    private func pathField(title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: ServerSettingsMetrics.rowSpacing) {
            DSFieldLabel(title)
            DSTextField(title, text: text, prompt: Text(placeholder))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .onSubmit { store.send(.saveButtonTapped) }
        }
        .environment(\.hasOuterFieldLabel, true)
    }
}

#Preview("Paths set") {
    let ffmpeg = FFmpegSettings(ffmpegPath: "/usr/local/bin/ffmpeg", ffprobePath: "/usr/local/bin/ffprobe")
    return NavigationStack {
        FFmpegSettingsView(store: Store(initialState: {
            var state = FFmpegSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.loaded = ffmpeg
            state.form.draft = ffmpeg
            state.form.phase = .loaded
            return state
        }()) { FFmpegSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings(ffmpeg: ffmpeg) }
        })
    }
}

#Preview("Invalid path") {
    let ffmpeg = FFmpegSettings()
    return NavigationStack {
        FFmpegSettingsView(store: Store(initialState: {
            var state = FFmpegSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.loaded = ffmpeg
            state.form.draft = FFmpegSettings(ffmpegPath: "ffmpeg", ffprobePath: "")
            state.form.phase = .loaded
            return state
        }()) { FFmpegSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings(ffmpeg: ffmpeg) }
        })
    }
}

#Preview("Failed") {
    NavigationStack {
        FFmpegSettingsView(store: Store(initialState: {
            var state = FFmpegSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.phase = .failed(ServerSettingsPreview.errorMessage)
            return state
        }()) { FFmpegSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in throw FilesClientError.offline }
        })
    }
}

#Preview("Not an admin") {
    NavigationStack {
        FFmpegSettingsView(store: Store(initialState: {
            var state = FFmpegSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.form.phase = .unavailable
            return state
        }()) { FFmpegSettingsFeature() } withDependencies: {
            $0.filesClient.fetchSystemSettings = { _ in SystemSettings() }
        })
    }
}
