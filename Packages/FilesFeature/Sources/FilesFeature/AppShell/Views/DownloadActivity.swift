#if os(macOS) || os(iOS)
    #if os(macOS)
        import AppKit
    #endif
    import ComposableArchitecture
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import FilesTransfers
    import Localization
    import SwiftUI

    @MainActor
    struct DownloadActivity {
        static let offlineRowID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x0F, 0xF1))

        let store: StoreOf<MainTabFeature>
        let locale: Locale

        var isActive: Bool {
            store.downloadQueue.isActive || store.offlineProgress.isActive
        }

        var offlineFailure: String? {
            guard case let .failed(message) = store.offlineProgress.phase else { return nil }
            return message
        }

        var hasFailures: Bool {
            store.downloadQueue.failedCount > 0 || offlineFailure != nil
        }

        var title: String {
            if store.downloadQueue.isActive {
                return store.downloadQueue.barTitle
            }
            return store.offlineProgress.isActive ? store.offlineProgress.barTitle : failureTitle
        }

        var failureTitle: String {
            store.downloadQueue.failedCount > 0
                ? TransferFailureText.downloads(store.downloadQueue.failedCount)
                : offlineFailure ?? ""
        }

        var fileName: String? {
            if store.downloadQueue.isActive {
                return store.downloadQueue.barDetail(locale: locale)
            }
            return store.offlineProgress.currentName.isEmpty ? nil : store.offlineProgress.currentName
        }

        var fraction: Double? {
            store.downloadQueue.isActive ? store.downloadQueue.currentJob?.progress : store.offlineProgress.barProgress
        }

        var timeLeft: String? {
            if store.downloadQueue.isActive {
                return DownloadProgressText.timeLeft(
                    store.downloadQueue.currentJob?.estimatedSecondsRemaining,
                    locale: locale
                )
            }
            return offlineTimeLeft
        }

        private var offlineTimeLeft: String? {
            DownloadProgressText.timeLeft(store.offlineProgress.secondsRemaining(now: .now), locale: locale)
        }

        var offlineRow: TransferQueueRow? {
            guard store.offlineProgress.phase.shouldShowOfflineBar || store.offlineProgress.phase == .waitingForNetwork
            else { return nil }
            return TransferQueueRow(
                id: Self.offlineRowID,
                name: store.offlineProgress.barTitle,
                status: store.offlineProgress.transferStatus(timeLeft: offlineTimeLeft),
                subtitle: store.offlineProgress.rowSubtitle
            )
        }

        func cancel() {
            if store.downloadQueue.isActive {
                store.send(.downloadQueue(.cancelAllButtonTapped))
            }
            if store.offlineProgress.isActive {
                store.send(.offline(.cancelButtonTapped), animation: DSMotion.stateFade)
            }
        }

        func clear() {
            store.send(.downloadQueue(.clearFinishedButtonTapped))
            if offlineFailure != nil {
                store.send(.offline(.dismissStatusButtonTapped), animation: DSMotion.stateFade)
            }
        }

        func retry() {
            if store.downloadQueue.failedCount > 0 {
                store.send(.downloadQueue(.retryAllFailedButtonTapped))
            }
            if offlineFailure != nil {
                store.send(.offline(.resyncButtonTapped), animation: DSMotion.stateFade)
            }
        }

        func cancelOfflineRow() {
            store.send(
                .offline(store.offlineProgress.isActive ? .cancelButtonTapped : .dismissStatusButtonTapped),
                animation: DSMotion.listDiff
            )
        }

        func retryOfflineRow() {
            store.send(.offline(.resyncButtonTapped), animation: DSMotion.listDiff)
        }

        var offlineSummary: TransferQueueSummary {
            TransferQueueSummary(
                done: store.offlineProgress.summaryText,
                failure: offlineFailure,
                timeLeft: offlineTimeLeft
            )
        }

        #if os(macOS)
            var queueActivity: OfflineQueueActivity {
                OfflineQueueActivity(
                    rowID: Self.offlineRowID,
                    row: offlineRow,
                    summary: offlineSummary,
                    fraction: fraction,
                    isActive: isActive,
                    cancelRow: cancelOfflineRow,
                    retryRow: retryOfflineRow
                )
            }
        #endif

        var ringProgress: Double? {
            isActive ? fraction ?? .zero : nil
        }

        func showAll() {
            store.send(.transfers(.transferSheetPresented(.downloads)))
        }

        func finishedNotification() -> DSToastMessage? {
            guard !isActive, hasFailures, store.transfers.transferSheet != .downloads else { return nil }
            return TransferQueue.downloads.finishedToast(failureTitle, clear: clear, retry: retry)
        }

        private var isShownInStorage: Bool {
            !store.downloadQueue.isActive && store.selectedTab == .settings
                && store.settings.categoryPath.last == .storage
        }

        func notification() -> DSToastMessage? {
            guard isActive, store.transfers.transferSheet != .downloads, !isShownInStorage else { return nil }
            return .transfer(
                title,
                id: TransferQueue.downloads.rawValue,
                icon: TransferQueue.downloads.icon,
                transfer: .init(
                    .init(fraction: fraction, fileName: fileName, timeLeft: timeLeft),
                    cancelTitle: TransferQueue.downloads.cancelTitle,
                    cancel: cancel
                ),
                action: (L10n.Menu.showAll, { store.send(.transfers(.transferToastShowAllButtonTapped(.downloads))) })
            )
        }
    }
#endif
