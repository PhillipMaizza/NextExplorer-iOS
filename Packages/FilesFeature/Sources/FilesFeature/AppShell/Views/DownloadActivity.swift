#if os(macOS) || os(iOS)
    #if os(macOS)
        import AppKit
    #endif
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    private enum OfflineRunReveal {
        case hidden
        case pending
        case shown
    }

    private enum Metrics {
        static let offlineShowDelay: Duration = .milliseconds(700)
    }

    @MainActor
    struct DownloadActivity {
        static let offlineRowID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x0F, 0xF1))

        let store: StoreOf<MainTabFeature>
        let locale: Locale

        private var titles: TransferStatusBars {
            TransferStatusBars(store: store)
        }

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
                return titles.downloadBarTitle
            }
            return store.offlineProgress.isActive ? titles.offlineBarTitle : failureTitle
        }

        var failureTitle: String {
            store.downloadQueue.failedCount > 0
                ? TransferFailureText.downloads(store.downloadQueue.failedCount)
                : offlineFailure ?? ""
        }

        var fileName: String? {
            if store.downloadQueue.isActive {
                return store.downloadQueue.currentJob?.fileName
            }
            return store.offlineProgress.currentName.isEmpty ? nil : store.offlineProgress.currentName
        }

        var fraction: Double? {
            store.downloadQueue.isActive ? store.downloadQueue.currentJob?.progress : titles.offlineBarProgress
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
                name: titles.offlineBarTitle,
                status: store.offlineProgress.transferStatus(timeLeft: offlineTimeLeft),
                subtitle: store.offlineProgress.rowSubtitle
            )
        }

        func cancel() {
            if store.downloadQueue.isActive {
                store.send(.downloadQueue(.cancelAllTapped))
            }
            if store.offlineProgress.isActive {
                store.send(.offline(.cancelTapped), animation: DSMotion.stateFade)
            }
        }

        func clear() {
            store.send(.downloadQueue(.clearFinishedTapped))
            if offlineFailure != nil {
                store.send(.offline(.dismissStatusTapped), animation: DSMotion.stateFade)
            }
        }

        func retry() {
            if store.downloadQueue.failedCount > 0 {
                store.send(.downloadQueue(.retryAllFailedTapped))
            }
            if offlineFailure != nil {
                store.send(.offline(.resyncTapped), animation: DSMotion.stateFade)
            }
        }

        func cancelOfflineRow() {
            store.send(
                .offline(store.offlineProgress.isActive ? .cancelTapped : .dismissStatusTapped),
                animation: DSMotion.listDiff
            )
        }

        func retryOfflineRow() {
            store.send(.offline(.resyncTapped), animation: DSMotion.listDiff)
        }

        var offlineSummary: TransferQueueSummary {
            TransferQueueSummary(
                done: store.offlineProgress.summaryText,
                failure: offlineFailure,
                timeLeft: offlineTimeLeft
            )
        }

        func showAll() {
            store.send(.downloadQueue(.barTapped))
        }

        func finishedNotification() -> DSToastMessage? {
            guard !isActive, hasFailures, !store.downloadQueue.isSheetPresented else { return nil }
            return .transfer(
                failureTitle,
                id: TransferQueue.downloads.rawValue,
                icon: TransferQueue.downloads.icon,
                fraction: nil,
                fileName: nil,
                timeLeft: nil,
                hasFailures: true,
                phase: .finished,
                actionTitle: L10n.Common.retry,
                action: retry,
                cancelTitle: L10n.Common.clear,
                cancel: clear
            )
        }

        func notification(onShowAll: @escaping () -> Void) -> DSToastMessage? {
            guard isActive, !store.downloadQueue.isSheetPresented else { return nil }
            return .transfer(
                title,
                id: TransferQueue.downloads.rawValue,
                icon: TransferQueue.downloads.icon,
                fraction: fraction,
                fileName: fileName,
                timeLeft: timeLeft,
                hasFailures: hasFailures,
                actionTitle: L10n.Menu.showAll,
                action: {
                    onShowAll()
                    showAll()
                },
                cancelTitle: TransferQueue.downloads.cancelTitle,
                cancel: cancel
            )
        }
    }

    #if os(macOS)
        enum MacMainWindow {
            @MainActor
            static func bringForward() {
                NSApp.windows
                    .first { $0.isVisible && $0.canBecomeMain && $0 !== NSApp.keyWindow && $0.title != L10n.Menu.about
                    }?
                    .makeKeyAndOrderFront(nil)
            }
        }
    #endif

    private struct DownloadActivityVisibility: ViewModifier {
        let store: StoreOf<MainTabFeature>
        @Binding var isVisible: Bool
        @State private var offlineRunReveal = OfflineRunReveal.hidden

        private var isOfflineVisible: Bool {
            switch store.offlineProgress.phase {
            case .failed: true
            case .preparing, .downloading: offlineRunReveal == .shown
            case .idle, .completed, .waitingForNetwork: false
            }
        }

        private var shouldShow: Bool {
            store.downloadQueue.isBarVisible || isOfflineVisible
        }

        func body(content: Content) -> some View {
            content
                .onChange(of: shouldShow, initial: true) { _, visible in isVisible = visible }
                .task(id: store.offlineProgress.isActive) {
                    guard store.offlineProgress.isActive else {
                        offlineRunReveal = .hidden
                        return
                    }
                    offlineRunReveal = .pending
                    try? await Task.sleep(for: Metrics.offlineShowDelay)
                    guard !Task.isCancelled, store.offlineProgress.isActive else { return }
                    offlineRunReveal = .shown
                }
        }
    }

    extension View {
        func downloadActivityVisible(_ store: StoreOf<MainTabFeature>, isVisible: Binding<Bool>) -> some View {
            modifier(DownloadActivityVisibility(store: store, isVisible: isVisible))
        }
    }
#endif
