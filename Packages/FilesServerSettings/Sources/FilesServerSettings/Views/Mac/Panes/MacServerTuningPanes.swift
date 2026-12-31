import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import FolderPickerFeature
import Localization
import SwiftUI

private enum Metrics {
    static let modeRowHeight: CGFloat = .size64
}

public struct RegularUploadSettingsPane: View {
    @Bindable var store: StoreOf<UploadSettingsFeature>

    public init(store: StoreOf<UploadSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.form.isUnavailable,
            unavailableMessage: L10n.UploadSettings.unavailable,
            failureMessage: store.form.phase.errorMessage,
            isLoadingFirstTime: store.form.isLoadingFirstTime,
            onAppear: { store.send(.onAppear) }
        ) {
            FormGroup {
                RegularSwitchRow(
                    title: L10n.UploadSettings.chunkedEnable,
                    isOn: $store.form.draft.isChunkedEnabled.sending(\.chunkedChanged)
                ) {
                    VStack(alignment: .leading, spacing: .space2) {
                        InfoLabel(L10n.UploadSettings.chunkedEnable, info: L10n.UploadSettings.chunkedEnableHelp)
                        Text(L10n.UploadSettings.chunkedEnablePlain)
                            .type(.body3(.regular), style: .secondary)
                    }
                }
                partSizeRow
                    .disabled(!store.form.draft.isChunkedEnabled)
                RegularSwitchRow(
                    L10n.UploadSettings.autoFallback,
                    help: L10n.UploadSettings.autoFallbackHelp,
                    isOn: $store.form.draft.isChunkedAutoFallback.sending(\.autoFallbackChanged)
                )
            }
        }
        .disabled(store.form.isSaving)
    }

    private var partSizeRow: some View {
        #if os(iOS)
            RegularStepperRow(
                L10n.UploadSettings.chunkSize,
                help: L10n.UploadSettings.chunkSizeHelp,
                value: store.chunkSizeMiB,
                range: UploadSettings.minChunkSizeMiB ... store.maxChunkSizeMiB,
                unit: .megabytes
            ) { store.send(.chunkSizeChanged($0)) }
        #else
            FormRow {
                FormRowTitle(
                    title: L10n.UploadSettings.chunkSize,
                    subtitle: L10n.UploadSettings.chunkSizeHelp
                )
            } control: {
                DSPopup(
                    L10n.UploadSettings.chunkSize,
                    valueLabel: L10n.UploadSettings.chunkSizeValue(store.chunkSizeMiB),
                    selection: $store.chunkSizeMiB.sending(\.chunkSizeChanged)
                ) {
                    ForEach(store.chunkSizeOptions, id: \.self) { mib in
                        Text(L10n.UploadSettings.chunkSizeValue(mib)).tag(mib)
                    }
                }
            }
        #endif
    }
}

public struct RegularFFmpegSettingsPane: View {
    @Bindable var store: StoreOf<FFmpegSettingsFeature>

    public init(store: StoreOf<FFmpegSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.form.isUnavailable,
            unavailableMessage: L10n.FfmpegSettings.unavailable,
            failureMessage: store.form.phase.errorMessage,
            isLoadingFirstTime: store.form.isLoadingFirstTime,
            onAppear: { store.send(.onAppear) }
        ) {
            pathCard(
                ServerProgram.ffmpeg.title,
                L10n.FfmpegSettings.ffmpegPlaceholder,
                $store.form.draft.ffmpegPath.sending(\.ffmpegPathChanged)
            )
            pathCard(
                ServerProgram.ffprobe.title,
                L10n.FfmpegSettings.ffprobePlaceholder,
                $store.form.draft.ffprobePath.sending(\.ffprobePathChanged)
            )
            if !store.isValid {
                DSNote(L10n.FfmpegSettings.invalid, kind: .error)
            }
        }
        .disabled(store.form.isSaving)
    }

    private func pathCard(_ title: String, _ placeholder: String, _ text: Binding<String>) -> some View {
        FormGroup(title, info: [L10n.FfmpegSettings.serverPathHelp, L10n.FfmpegSettings.defaultHelp]) {
            DialogField(L10n.FfmpegSettings.ffmpegPath) {
                DSTextField(title, text: text, prompt: placeholder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .monospaced()
            }
            .padding(.space16)
        }
    }
}

public struct RegularSearchIndexSettingsPane: View {
    @Bindable var store: StoreOf<SearchIndexSettingsFeature>

    public init(store: StoreOf<SearchIndexSettingsFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.SearchIndexSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.isLoadingFirstTime,
            onAppear: { store.send(.onAppear) }
        ) {
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup {
                    RegularSwitchRow(
                        L10n.SearchIndexSettings.running,
                        help: L10n.SearchIndexSettings.runningHelp,
                        isOn: $store.choice.sending(\.choiceChanged)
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
                displayedPaths: store.isLoadingFirstTime ? ServerSettingsPlaceholder.paths : store.displayedPaths,
                checkedPaths: store.isLoadingFirstTime ? ServerSettingsPlaceholder.paths : store.draftPaths,
                newPath: $store.newPath.sending(\.newPathChanged),
                isAddEnabled: store.isAddEnabled,
                isEnabled: store.choice,
                onAdd: { store.send(.addPathButtonTapped, animation: DSMotion.listDiff) },
                onChooseFolder: { store.send(.chooseFolderButtonTapped) },
                onToggle: { store.send(.pathToggled($0), animation: DSMotion.stateFade) }
            )
            if let error = store.newPathError {
                DSNote(error, kind: .error)
            }
        }
        .disabled(store.isSaving)
        #if os(iOS)
            .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) {
                DestinationPickerView(store: $0)
            }
        #endif
    }
}

public struct RegularFolderSizeSettingsPane: View {
    @Bindable var store: StoreOf<FolderSizeSettingsFeature>

    public init(store: StoreOf<FolderSizeSettingsFeature>) {
        self.store = store
    }

    private var modeTitle: some View {
        FormRowTitle(title: L10n.FolderSizeSettings.running, subtitle: L10n.FolderSizeSettings.runningHelp)
    }

    private func modePicker(isFullWidth: Bool) -> some View {
        DSSegmentedControl(
            L10n.FolderSizeSettings.running,
            options: FolderSizeMode.allCases,
            selection: $store.choice.sending(\.choiceChanged),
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

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.FolderSizeSettings.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.isLoadingFirstTime,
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
                displayedPaths: store.isLoadingFirstTime ? ServerSettingsPlaceholder.paths : store.displayedPaths,
                checkedPaths: store.isLoadingFirstTime ? ServerSettingsPlaceholder.paths : store.draftPaths,
                newPath: $store.newPath.sending(\.newPathChanged),
                isAddEnabled: store.isAddEnabled,
                isEnabled: store.choice != .off,
                onAdd: { store.send(.addPathButtonTapped, animation: DSMotion.listDiff) },
                onChooseFolder: { store.send(.chooseFolderButtonTapped) },
                onToggle: { store.send(.pathToggled($0), animation: DSMotion.stateFade) }
            )
            if let error = store.newPathError {
                DSNote(error, kind: .error)
            }
        }
        .disabled(store.isSaving)
        #if os(iOS)
            .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) {
                DestinationPickerView(store: $0)
            }
        #endif
    }
}

#Preview("Uploads") {
    let uploads = UploadSettings(isChunkedEnabled: true, chunkSizeBytes: 16 * UploadSettings.bytesPerMiB)
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.form.loaded = uploads
    state.form.draft = uploads
    state.form.phase = .loaded
    return RegularUploadSettingsPane(store: Store(initialState: state) { UploadSettingsFeature() } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(uploads: uploads) }
    })
}

#Preview("Uploads loading") {
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.form.phase = .loading
    return RegularUploadSettingsPane(store: Store(initialState: state) { EmptyReducer() })
}

#Preview("Uploads failed") {
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.form.phase = .failed(L10n.Common.retry)
    return RegularUploadSettingsPane(store: Store(initialState: state) { EmptyReducer() })
}

#Preview("Uploads unavailable") {
    var state = UploadSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.form.phase = .unavailable
    return RegularUploadSettingsPane(store: Store(initialState: state) { EmptyReducer() })
}

#Preview("FFmpeg") {
    let ffmpeg = FFmpegSettings(ffmpegPath: "/usr/local/bin/ffmpeg", ffprobePath: "/usr/local/bin/ffprobe")
    var state = FFmpegSettingsFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.form.loaded = ffmpeg
    state.form.draft = ffmpeg
    state.form.phase = .loaded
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
