import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let previewOfflineSizeBytes: Int64 = 48_000_000
    #if os(macOS)
        static var usageType: Typography.TextType {
            .headline1
        }
    #else
        static var usageType: Typography.TextType {
            .headline4
        }
    #endif
}

/// The Storage pane: the local cache, the files kept for offline use, and the server's disks.
struct RegularStorageSettingsTab: View {
    let store: StoreOf<SettingsFeature>
    @AppStorage(AppStorageKeys.preferOfflineMedia) private var shouldPreferOfflineMedia = true
    @AppStorage(AppStorageKeys.keepClipboardAfterCopy) private var shouldKeepClipboard = false
    @Environment(\.locale) private var locale

    private var progress: OfflineDownloadProgress {
        store.offlineProgress
    }

    private var hasServerUsage: Bool {
        store.serverInfo.isVolumeUsageEnabled && !store.serverInfo.serverUsage.isEmpty
    }

    var body: some View {
        FormPage {
            FormColumns {
                VStack(alignment: .leading, spacing: .space24) {
                    if hasServerUsage {
                        serverStorageGroup
                    }
                    VStack(alignment: .leading, spacing: .space8) {
                        offlineGroup
                        FormFootnote(L10n.Offline.tunnelSpeedNote)
                    }
                }
            } trailing: {
                VStack(alignment: .leading, spacing: .space24) {
                    cacheGroup
                    #if os(iOS)
                        pastingGroup
                    #endif
                }
            }
        }
    }

    #if os(iOS)
        private var pastingGroup: some View {
            FormGroup(L10n.Settings.sectionPasting) {
                RegularSwitchRow(
                    L10n.Settings.toggleKeepClipboard,
                    help: L10n.Settings.toggleKeepClipboardSubtitle,
                    isOn: $shouldKeepClipboard
                )
            }
        }
    #endif

    private var serverStorageGroup: some View {
        FormGroup(L10n.Settings.sectionServerStorage) {
            VStack(alignment: .leading, spacing: .space16) {
                ForEach(store.serverInfo.serverUsage) { row in
                    volumeUsage(row)
                }
            }
            .padding(.space16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func volumeUsage(_ row: SettingsFeature.VolumeUsage) -> some View {
        let isMeaningful = row.usage?.isMeaningful ?? false
        return VStack(alignment: .leading, spacing: .space8) {
            if store.serverInfo.serverUsage.count > 1 || !isMeaningful {
                Text(row.volume.name).type(.body3(.regular), style: .secondary)
            }
            if let usage = row.usage, isMeaningful {
                Text(usage.usedCaption)
                    .type(Metrics.usageType)
                    .monospacedDigit()
                DSUsageBar(fraction: usage.fraction)
            } else if row.answer == .waiting {
                DSSpinner(size: .small)
            } else if row.answer == .failed {
                Text(L10n.Common.loadFailedTitle).type(.body3(.regular), style: .secondary)
            }
        }
    }

    private var cacheFootnote: String {
        #if os(macOS)
            L10n.Settings.storageFootnoteMac
        #else
            L10n.Settings.storageFootnoteDevice
        #endif
    }

    private var cacheGroup: some View {
        FormGroup(L10n.MacSettings.cache) {
            FormRow {
                FormRowTitle(title: L10n.MacSettings.cachedFiles, subtitle: cacheFootnote)
            } control: {
                HStack(spacing: .space12) {
                    sizeValue(store.storage.cacheSize)
                    Button(L10n.Settings.rowClearCache) { store.send(.storage(.clearCacheButtonTapped)) }
                        .buttonStyle(.ds(.secondary, size: .small))
                        .disabled(store.storage.clearCachePhase.isRunning || store.storage.cacheSize == 0)
                }
                .fixedSize()
            }
        }
    }

    private var offlineGroup: some View {
        FormGroup(L10n.Offline.sectionTitle) {
            FormRow {
                FormRowTitle(title: L10n.Offline.manageTitle, subtitle: L10n.Offline.footnote)
            } control: {
                HStack(spacing: .space12) {
                    if progress.phase == .preparing {
                        DSSpinner(size: .small)
                        Button(L10n.Common.cancel) { store.send(.offline(.cancelOfflineDownloadButtonTapped)) }
                            .buttonStyle(.ds(.secondary, size: .small))
                    } else {
                        sizeValue(store.offline.offlineSize)
                    }
                    if !progress.isActive {
                        Button(L10n.Offline.settingsRow) { store.send(.offline(.offlineDownloadButtonTapped)) }
                            .buttonStyle(.ds(.secondary, size: .small))
                    }
                }
                .fixedSize()
            }
            if !progress.isActive, progress.phase == .waitingForNetwork {
                OfflineWaitingNote(
                    onResync: store.offline.offlineSize > 0
                        ? { store.send(.offline(.resyncOfflineButtonTapped)) }
                        : nil
                )
                .padding(.space16)
            }
            if !progress.isActive, store.offline.offlineSize > 0 {
                Button { store.send(.offline(.offlineManageButtonTapped)) } label: {
                    FormRow(L10n.Offline.manageRow) {
                        DSChevron()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                RegularSwitchRow(
                    L10n.Offline.preferOfflineToggle,
                    help: L10n.Offline.preferOfflineSubtitle,
                    isOn: $shouldPreferOfflineMedia
                )
            }
            if progress.phase == .downloading {
                RegularOfflineProgress(
                    progress: progress,
                    timeLeft: DownloadProgressText.timeLeft(progress.secondsRemaining(now: .now), locale: locale),
                    onShowAll: { store.send(.offline(.openDownloadQueueButtonTapped)) },
                    onCancel: { store.send(.offline(.cancelOfflineDownloadButtonTapped)) }
                )
                .padding(.horizontal, .space16)
                .padding(.vertical, .space12)
            }
            #if os(macOS)
                if case let .failed(message) = progress.phase {
                    DSNote(message, kind: .error)
                }
            #endif
            if !progress.isActive, store.offline.offlineSize > 0 {
                FormRow {
                    HStack(spacing: .space8) {
                        Button(L10n.Offline.resyncRow) { store.send(.offline(.resyncOfflineButtonTapped)) }
                            .buttonStyle(.ds(.secondary, size: .small))
                        Button(L10n.Offline.removeRow, role: .destructive) {
                            store.send(.offline(.removeOfflineButtonTapped))
                        }
                        .buttonStyle(.ds(.secondary, size: .small))
                    }
                } control: {
                    EmptyView()
                }
            }
        }
    }

    private func sizeValue(_ bytes: Int64) -> some View {
        Text(FileSizeFormat.string(bytes))
            .type(.body2(.regular), style: .secondary)
            .monospacedDigit()
    }
}

/// A running offline download: what it is on, how far along, and a way to stop it.
private struct RegularOfflineProgress: View {
    let progress: OfflineDownloadProgress
    let timeLeft: String?
    let onShowAll: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            HStack(alignment: .firstTextBaseline, spacing: .space16) {
                Text(progress.barTitle)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: .zero)
                RegularTransferProgressLabel(timeLeft: timeLeft, fraction: progress.fractionComplete)
            }
            DSProgressBar(value: progress.fractionComplete)
            HStack(spacing: .space8) {
                Text(L10n.Offline.progressCount(progress.currentFileNumber, progress.filesTotal))
                    .type(.body3(.regular), style: .secondary)
                    .monospacedDigit()
                Spacer()
                Button(L10n.Menu.showAll, action: onShowAll)
                    .buttonStyle(.ds(.secondary, size: .small))
                Button(L10n.Common.cancel, action: onCancel)
                    .buttonStyle(.ds(.secondary, size: .small))
            }
        }
    }
}

#Preview("Storage") {
    RegularStorageSettingsTab(store: Store(initialState: .preview) { SettingsFeature() })
        .previewCanvas(.settingsPane)
}

#Preview("Storage: offline files") {
    var state = SettingsFeature.State.preview
    state.offline.offlineSize = Metrics.previewOfflineSizeBytes
    return RegularStorageSettingsTab(store: Store(initialState: state) { SettingsFeature() })
        .previewCanvas(.settingsWindow)
}

#Preview("Storage: offline waiting for network") {
    @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) var progress = OfflineDownloadProgress()
    $progress.withLock { $0.phase = .waitingForNetwork }
    var state = SettingsFeature.State.preview
    state.offline.offlineSize = Metrics.previewOfflineSizeBytes
    return RegularStorageSettingsTab(store: Store(initialState: state) { SettingsFeature() })
        .previewCanvas(.settingsPane)
}

#Preview("Storage: offline downloading") {
    @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) var progress = OfflineDownloadProgress()
    $progress.withLock {
        $0.phase = .downloading
        $0.currentName = "Trip plan.pdf"
        $0.filesTotal = 12
        $0.filesDone = 4
        $0.unitsDone = 4.5
        $0.downloadStartedAt = .now.addingTimeInterval(-30)
    }
    return RegularStorageSettingsTab(store: Store(initialState: .preview) { SettingsFeature() })
        .previewCanvas(.settingsPane)
}
