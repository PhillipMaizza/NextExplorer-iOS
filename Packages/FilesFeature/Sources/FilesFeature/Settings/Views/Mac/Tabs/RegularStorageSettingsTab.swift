import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let usageBarHeight: CGFloat = .size12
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
                DSUsageBar(fraction: usage.fraction, height: Metrics.usageBarHeight)
            } else if row.usage == nil {
                DSSpinner(size: .small)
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
                sizeValue(store.storage.cacheSize)
            }
            FormRow {
                Spacer(minLength: .zero)
            } control: {
                Button(L10n.Settings.rowClearCache) { store.send(.storage(.clearCacheButtonTapped)) }
                    .buttonStyle(.regularDS(.secondary, size: .small))
                    .disabled(store.storage.clearCachePhase.isRunning || store.storage.cacheSize == 0)
            }
        }
    }

    private var offlineGroup: some View {
        FormGroup(L10n.Offline.sectionTitle) {
            FormRow {
                FormRowTitle(title: L10n.Offline.manageTitle, subtitle: L10n.Offline.footnote)
            } control: {
                sizeValue(store.offline.offlineSize)
            }
            if !progress.isActive {
                FormRow {
                    if progress.phase == .waitingForNetwork {
                        OfflineWaitingNote(
                            onResync: store.offline.offlineSize > 0
                                ? { store.send(.offline(.resyncOfflineButtonTapped)) }
                                : nil
                        )
                    } else {
                        Spacer(minLength: .zero)
                    }
                } control: {
                    Button(L10n.Offline.settingsRow) { store.send(.offline(.offlineDownloadButtonTapped)) }
                        .buttonStyle(.regularDS(.secondary, size: .small))
                }
            }
            if !progress.isActive, store.offline.offlineSize > 0 {
                Button { store.send(.offline(.offlineManageButtonTapped)) } label: {
                    FormRow(L10n.Offline.manageRow) {
                        IconKit.chevronRight
                            .imageScale(.small)
                            .foregroundStyle(Color.regularChromeSecondary)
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
            if progress.isActive {
                RegularOfflineProgress(
                    progress: progress,
                    timeLeft: DownloadProgressText.timeLeft(progress.secondsRemaining(now: .now), locale: locale),
                    onShowAll: {
                        #if os(macOS)
                            MacMainWindow.bringForward()
                        #endif
                        store.send(.offline(.openDownloadQueueButtonTapped))
                    },
                    onCancel: { store.send(.offline(.cancelOfflineDownloadButtonTapped)) }
                )
                .padding(.horizontal, .space16)
                .padding(.vertical, .space12)
            }
            if case let .failed(message) = progress.phase {
                DSNote(message, kind: .error)
            }
            if !progress.isActive, store.offline.offlineSize > 0 {
                FormRow {
                    HStack(spacing: .space8) {
                        Button(L10n.Offline.resyncRow) { store.send(.offline(.resyncOfflineButtonTapped)) }
                            .buttonStyle(.regularDS(.secondary, size: .small))
                        Button(L10n.Offline.removeRow, role: .destructive) {
                            store.send(.offline(.removeOfflineButtonTapped))
                        }
                        .buttonStyle(.regularDS(.secondary, size: .small))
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

    private var fraction: Double? {
        progress.phase == .preparing ? nil : progress.fractionComplete
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            HStack(alignment: .firstTextBaseline, spacing: .space16) {
                Text(progress.barTitle)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: .zero)
                RegularTransferProgressLabel(timeLeft: timeLeft, fraction: fraction)
            }
            RegularProgressBar(value: fraction, tint: .positive)
            HStack(spacing: .space8) {
                Text(L10n.Offline.progressCount(progress.currentFileNumber, progress.filesTotal))
                    .type(.body3(.regular), style: .secondary)
                    .monospacedDigit()
                Spacer()
                Button(L10n.Menu.showAll, action: onShowAll)
                    .buttonStyle(.regularDS(.secondary, size: .small))
                Button(L10n.Common.cancel, action: onCancel)
                    .buttonStyle(.regularDS(.secondary, size: .small))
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
