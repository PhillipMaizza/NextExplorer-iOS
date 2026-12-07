import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

private enum Metrics {
    static let pathFieldWidth: CGFloat = 340
    static let modeRowHeight: CGFloat = .size64
}

struct RegularUploadSettingsPane: View {
    @Bindable var store: StoreOf<UploadSettingsFeature>

    var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.UploadSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading && store.loaded == nil,
            onAppear: { store.send(.onAppear) }
        ) {
            FormGroup {
                RegularSwitchRow(
                    L10n.UploadSettings.chunkedEnable,
                    help: L10n.UploadSettings.chunkedEnableHelp,
                    isOn: $store.draft.isChunkedEnabled.sending(\.chunkedChanged)
                )
                FormRow {
                    FormRowTitle(
                        title: L10n.UploadSettings.chunkSize,
                        subtitle: L10n.UploadSettings.chunkSizeHelp
                    )
                } control: {
                    DSPopup(
                        L10n.UploadSettings.chunkSize,
                        valueLabel: L10n.UploadSettings.chunkSizeValue(store.chunkSizeMiB),
                        selection: Binding(get: { store.chunkSizeMiB }, set: { store.send(.chunkSizeChanged($0)) })
                    ) {
                        ForEach(store.chunkSizeOptions, id: \.self) { mib in
                            Text(L10n.UploadSettings.chunkSizeValue(mib)).tag(mib)
                        }
                    }
                }
                .disabled(!store.draft.isChunkedEnabled)
                RegularSwitchRow(
                    L10n.UploadSettings.autoFallback,
                    help: L10n.UploadSettings.autoFallbackHelp,
                    isOn: $store.draft.isChunkedAutoFallback.sending(\.autoFallbackChanged)
                )
            }
            if let error = store.errorMessage {
                DSNote(error, kind: .error)
            }
        }
        .disabled(store.isSaving)
    }
}

struct RegularFFmpegSettingsPane: View {
    @Bindable var store: StoreOf<FFmpegSettingsFeature>

    var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.FfmpegSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading && store.loaded == nil,
            onAppear: { store.send(.onAppear) }
        ) {
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup {
                    pathRow(
                        L10n.FfmpegSettings.ffmpegPath,
                        L10n.FfmpegSettings.ffmpegPlaceholder,
                        $store.draft.ffmpegPath.sending(\.ffmpegPathChanged)
                    )
                    pathRow(
                        L10n.FfmpegSettings.ffprobePath,
                        L10n.FfmpegSettings.ffprobePlaceholder,
                        $store.draft.ffprobePath.sending(\.ffprobePathChanged)
                    )
                }
                FormFootnote(L10n.FfmpegSettings.containerPathHelp, L10n.FfmpegSettings.defaultHelp)
            }
            if !store.isValid {
                DSNote(L10n.FfmpegSettings.invalid, kind: .error)
            }
            if let error = store.errorMessage {
                DSNote(error, kind: .error)
            }
        }
        .disabled(store.isSaving)
    }

    private func pathRow(_ title: String, _ placeholder: String, _ text: Binding<String>) -> some View {
        FormRow(title) {
            DSTextField(title, text: text, prompt: placeholder)
                .autocorrectionDisabled()
                .monospaced()
                .frame(width: Metrics.pathFieldWidth)
        }
    }
}

struct RegularSearchIndexSettingsPane: View {
    @Bindable var store: StoreOf<SearchIndexSettingsFeature>

    var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.SearchIndexSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading && store.loaded == nil,
            onAppear: { store.send(.onAppear) }
        ) {
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup {
                    RegularSwitchRow(
                        L10n.SearchIndexSettings.running,
                        help: L10n.SearchIndexSettings.runningHelp,
                        isOn: Binding(get: { store.isEnabled }, set: { store.send(.choiceChanged($0)) })
                    )
                    .disabled(store.isChoiceLocked)
                }
                if let lockedBy = store.lockedBy {
                    FormFootnote(L10n.SearchIndexSettings.locked(lockedBy))
                }
            }
            RegularExcludedPathsGroups(
                environmentTitle: L10n.SearchIndexSettings.environment,
                additionalTitle: L10n.SearchIndexSettings.additional,
                emptyTitle: L10n.SearchIndexSettings.none,
                placeholder: L10n.SearchIndexSettings.placeholder,
                addTitle: L10n.SearchIndexSettings.addButton,
                environmentPaths: store.environmentPaths,
                displayedPaths: store.displayedPaths,
                checkedPaths: store.draftPaths,
                newPath: $store.newPath.sending(\.newPathChanged),
                isAddEnabled: store.isAddEnabled,
                isEnabled: store.isEnabled,
                onAdd: { store.send(.addPathTapped, animation: DSMotion.listDiff) },
                onToggle: { store.send(.pathToggled($0), animation: DSMotion.stateFade) }
            )
            if let error = store.newPathError ?? store.errorMessage {
                DSNote(error, kind: .error)
            }
        }
        .disabled(store.isSaving)
    }
}

struct RegularFolderSizeSettingsPane: View {
    @Bindable var store: StoreOf<FolderSizeSettingsFeature>

    private var modeTitle: some View {
        FormRowTitle(title: L10n.FolderSizeSettings.running, subtitle: L10n.FolderSizeSettings.runningHelp)
    }

    private func modePicker(isFullWidth: Bool) -> some View {
        DSSegmentedControl(
            L10n.FolderSizeSettings.running,
            options: FolderSizeMode.allCases,
            selection: Binding(get: { store.mode }, set: { store.send(.choiceChanged($0)) }),
            isFullWidth: isFullWidth
        ) { $0.title }
            .disabled(store.isChoiceLocked)
    }

    private var modeRow: some View {
        #if os(macOS)
            FormRow { modeTitle } control: { modePicker(isFullWidth: false) }
                .frame(minHeight: Metrics.modeRowHeight)
        #else
            VStack(alignment: .leading, spacing: .space12) {
                modeTitle
                modePicker(isFullWidth: true)
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space12)
        #endif
    }

    var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.FolderSizeSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading && store.loaded == nil,
            onAppear: { store.send(.onAppear) }
        ) {
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup {
                    modeRow
                }
                if let lockedBy = store.lockedBy {
                    FormFootnote(L10n.FolderSizeSettings.locked(lockedBy))
                }
            }
            RegularExcludedPathsGroups(
                environmentTitle: L10n.FolderSizeSettings.environment,
                additionalTitle: L10n.FolderSizeSettings.additional,
                emptyTitle: L10n.FolderSizeSettings.none,
                placeholder: L10n.FolderSizeSettings.placeholder,
                addTitle: L10n.FolderSizeSettings.addButton,
                environmentPaths: store.environmentPaths,
                displayedPaths: store.displayedPaths,
                checkedPaths: store.draftPaths,
                newPath: $store.newPath.sending(\.newPathChanged),
                isAddEnabled: store.isAddEnabled,
                isEnabled: store.mode != .off,
                onAdd: { store.send(.addPathTapped, animation: DSMotion.listDiff) },
                onToggle: { store.send(.pathToggled($0), animation: DSMotion.stateFade) }
            )
            if let error = store.newPathError ?? store.errorMessage {
                DSNote(error, kind: .error)
            }
        }
        .disabled(store.isSaving)
    }
}

#Preview("Uploads") {
    let uploads = UploadSettings(isChunkedEnabled: true, chunkSizeBytes: 16 * UploadSettings.bytesPerMiB)
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.loaded = uploads
    state.draft = uploads
    state.phase = .loaded
    return RegularUploadSettingsPane(store: Store(initialState: state) { UploadSettingsFeature() } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(uploads: uploads) }
    })
}

#Preview("Uploads loading") {
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.phase = .loading
    return RegularUploadSettingsPane(store: Store(initialState: state) { EmptyReducer() })
}

#Preview("Uploads failed") {
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.phase = .failed(L10n.Common.retry)
    return RegularUploadSettingsPane(store: Store(initialState: state) { EmptyReducer() })
}

#Preview("Uploads unavailable") {
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.phase = .unavailable
    return RegularUploadSettingsPane(store: Store(initialState: state) { EmptyReducer() })
}

#Preview("FFmpeg") {
    let ffmpeg = FFmpegSettings(ffmpegPath: "/usr/local/bin/ffmpeg", ffprobePath: "/usr/local/bin/ffprobe")
    var state = FFmpegSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.loaded = ffmpeg
    state.draft = ffmpeg
    state.phase = .loaded
    return RegularFFmpegSettingsPane(store: Store(initialState: state) { FFmpegSettingsFeature() } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(ffmpeg: ffmpeg) }
    })
}

#Preview("Search index") {
    let value = SearchIndexSettings(
        isEnabled: true,
        excluded: ExcludedPaths(
            paths: [SampleName.backups, SampleName.tmpCache],
            environmentPaths: [SampleName.nodeModules]
        )
    )
    var state = SearchIndexSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.loaded = value
    state.draftPaths = value.excluded.paths
    state.phase = .loaded
    return RegularSearchIndexSettingsPane(store: Store(initialState: state) {
        SearchIndexSettingsFeature()
    } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(searchIndex: value) }
    })
}

#Preview("Search index, path outside the volumes") {
    let value = SearchIndexSettings(isEnabled: true, excluded: ExcludedPaths(paths: [SampleName.backups]))
    var state = SearchIndexSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.loaded = value
    state.draftPaths = value.excluded.paths
    state.newPath = "../Backups"
    state.phase = .loaded
    return RegularSearchIndexSettingsPane(store: Store(initialState: state) {
        SearchIndexSettingsFeature()
    } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(searchIndex: value) }
    })
}

#Preview("Folder sizes") {
    let value = FolderSizeSettings(
        mode: .shallow,
        excluded: ExcludedPaths(paths: [SampleName.backups], environmentPaths: [SampleName.nodeModules])
    )
    var state = FolderSizeSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.loaded = value
    state.draftPaths = value.excluded.paths
    state.phase = .loaded
    return RegularFolderSizeSettingsPane(store: Store(initialState: state) {
        FolderSizeSettingsFeature()
    } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(folderSize: value) }
    })
}
