import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI

private enum Constants {
    static let progressSpacing: CGFloat = .space8
    static let statusPulseOpacity: Double = 0.55
    static let statusPulseDuration: Double = 1.1
    static let preparingBarHeight: CGFloat = 6
    static let preparingBarOpacity: Double = 0.3
}

/// The Offline section: a row to open the file/folder chooser, a live progress block while a
/// download runs (kept advancing by the session lifetime engine even while the user is elsewhere),
/// and, once idle, how much is available offline with a way to remove it.
struct OfflineSettingsSection: View {
    let store: StoreOf<SettingsFeature>
    let filter: SettingsSearchFilter
    @AppStorage(AppStorageKeys.preferOfflineMedia) private var shouldPreferOfflineMedia = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isStatusPulsing = false

    private var progress: OfflineDownloadProgress {
        store.offlineProgress
    }

    var body: some View {
        if filter.anyMatch([
            L10n.Offline.settingsRow,
            L10n.Offline.resyncRow,
            L10n.Offline.preferOfflineToggle,
            L10n.Offline.removeRow,
        ]) {
            Section {
                if filter.matches(L10n.Offline.settingsRow) {
                    VStack(alignment: .leading, spacing: .space4) {
                        DSNavigationRow(
                            title: L10n.Offline.settingsRow,
                            icon: IconKit.availableOffline,
                            accessory: .chevron
                        ) {
                            store.send(.offline(.offlineDownloadButtonTapped))
                        }
                        .disabled(progress.isActive)
                        .settingsDimmed(progress.isActive)
                        if progress.phase == .waitingForNetwork {
                            OfflineWaitingNote(
                                onResync: store
                                    .offline.offlineSize > 0
                                    ? { store.send(.offline(.resyncOfflineButtonTapped)) }
                                    : nil
                            )
                        }
                    }
                }

                if progress.isActive {
                    progressRow
                }

                if case let .failed(message) = progress.phase {
                    DSNote(message, kind: .error)
                }

                if !progress.isActive, store.offline.offlineSize > 0 {
                    if filter.matches(L10n.Offline.resyncRow) {
                        DSNavigationRow(
                            title: L10n.Offline.resyncRow,
                            icon: IconKit.retry,
                            accessory: .none
                        ) {
                            store.send(.offline(.resyncOfflineButtonTapped))
                        }
                    }
                    if filter.matches(L10n.Offline.preferOfflineToggle) {
                        DSToggleRow(
                            title: L10n.Offline.preferOfflineToggle,
                            subtitle: L10n.Offline.preferOfflineSubtitle,
                            icon: IconKit.play,
                            isOn: $shouldPreferOfflineMedia
                        )
                    }
                    if filter.matches(L10n.Offline.removeRow) {
                        DSNavigationRow(
                            title: L10n.Offline.removeRow,
                            icon: IconKit.delete,
                            accessory: .detail(FileSizeFormat.string(store.offline.offlineSize)),
                            role: .destructive
                        ) {
                            store.send(.offline(.removeOfflineButtonTapped))
                        }
                    }
                }
            } header: {
                SettingsSectionHeader(L10n.Offline.sectionTitle)
            } footer: {
                if !filter.isActive {
                    VStack(alignment: .leading, spacing: .space8) {
                        Text(footerText)
                        Text(L10n.Offline.tunnelSpeedNote)
                    }
                    .type(.body3(.regular), style: .tertiary)
                    .listFooterEdge()
                }
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }

    private var footerText: String {
        if progress.phase == .completed, store.offline.offlineSize > 0 {
            return L10n.Offline.available(FileSizeFormat.string(store.offline.offlineSize))
        }
        return L10n.Offline.footnote
    }

    private var progressRow: some View {
        VStack(alignment: .leading, spacing: Constants.progressSpacing) {
            Text(progress.barTitle)
                .type(.body3(.regular), style: .secondary)
                .lineLimit(1)
                // A slow breathing fade while a sync runs, so the row reads as actively working.
                .animation(
                    reduceMotion
                        ? nil
                        : DSMotion.pulse(duration: Constants.statusPulseDuration)
                ) {
                    $0.opacity(isStatusPulsing ? Constants.statusPulseOpacity : 1)
                }
                .onAppear { isStatusPulsing = true }
            if progress.phase == .preparing {
                // No count yet while we walk the folders: an indeterminate shimmer reads as "working".
                Capsule()
                    .fill(Color.accent.opacity(Constants.preparingBarOpacity))
                    .frame(height: Constants.preparingBarHeight)
                    .shimmering()
            } else {
                DSProgressBar(value: progress.fractionComplete)
            }
            HStack {
                Text(L10n.Offline.progressCount(progress.currentFileNumber, progress.filesTotal))
                    .type(.body3(.regular), style: .tertiary)
                    .monospacedDigit()
                Spacer()
                Button {
                    store.send(.offline(.cancelOfflineDownloadButtonTapped))
                } label: {
                    Text(L10n.Common.cancel)
                        .type(.body3(.semibold), style: .link)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, .space4)
    }
}

private enum PreviewFixture {
    static let serverURL = SampleServer.url
    static let user = User.preview
    static let offlineSizeBytes: Int64 = 48_000_000
    static let filesTotal = 12
    static let filesDone = 5
}

@MainActor
private func offlinePreviewStore(
    phase: OfflineDownloadProgress.Phase, offlineSize: Int64 = PreviewFixture.offlineSizeBytes
) -> StoreOf<SettingsFeature> {
    @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) var progress = OfflineDownloadProgress()
    $progress.withLock {
        $0.phase = phase
        $0.filesTotal = PreviewFixture.filesTotal
        $0.filesDone = PreviewFixture.filesDone
        $0.unitsDone = Double(PreviewFixture.filesDone)
        $0.currentName = SampleName.reportPDF
    }
    var state = SettingsFeature.State(serverURL: PreviewFixture.serverURL, user: PreviewFixture.user)
    state.offline.offlineSize = offlineSize
    return Store(initialState: state) { SettingsFeature() }
}

#Preview("Offline: idle") {
    List { OfflineSettingsSection(store: offlinePreviewStore(phase: .idle), filter: SettingsSearchFilter(query: "")) }
}

#Preview("Offline: nothing downloaded") {
    List { OfflineSettingsSection(
        store: offlinePreviewStore(phase: .idle, offlineSize: 0),
        filter: SettingsSearchFilter(query: "")
    ) }
}

#Preview("Offline: downloading") {
    List { OfflineSettingsSection(
        store: offlinePreviewStore(phase: .downloading),
        filter: SettingsSearchFilter(query: "")
    ) }
}

#Preview("Offline: waiting for network") {
    List { OfflineSettingsSection(
        store: offlinePreviewStore(phase: .waitingForNetwork),
        filter: SettingsSearchFilter(query: "")
    ) }
}

#Preview("Offline: failed") {
    List { OfflineSettingsSection(
        store: offlinePreviewStore(phase: .failed(ServerSettingsPreview.errorMessage)),
        filter: SettingsSearchFilter(query: "")
    ) }
}
