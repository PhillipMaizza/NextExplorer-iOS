import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI
#if os(macOS)
    import AppKit
#endif

struct MainTabToasts: ViewModifier {
    let store: StoreOf<MainTabFeature>
    let extraBottomInset: CGFloat

    @State private var uploadMessage: DSToastMessage?
    @State private var downloadMessage: DSToastMessage?
    @State private var signedOutMessage: DSToastMessage?
    @State private var saveFailedMessage: DSToastMessage?
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif
    #if os(macOS) || os(iOS)
        @Environment(\.locale) private var locale
        @State private var uploadTransfer: DSToastMessage?
        @State private var downloadTransfer: DSToastMessage?
        @State private var isDownloadActivityShown = false
        @Binding var closedTransfers: Set<TransferQueue>
    #endif

    func body(content: Content) -> some View {
        #if os(macOS) || os(iOS)
            outcomes(content)
                .dsToast(transferBinding(.uploads, $uploadTransfer), extraBottomInset: extraBottomInset)
                .dsToast(transferBinding(.downloads, $downloadTransfer), extraBottomInset: extraBottomInset)
                .onChange(of: transferMessage(.uploads), initial: true) { _, message in
                    uploadTransfer = closedTransfers.contains(.uploads) ? nil : message
                }
                .onChange(of: transferMessage(.downloads), initial: true) { _, message in
                    downloadTransfer = closedTransfers.contains(.downloads) ? nil : message
                }
                .onChange(of: store.uploads.isActive) { _, _ in
                    closedTransfers.remove(.uploads)
                }
                .onChange(of: store.downloadQueue.isActive || store.offlineProgress.isActive) { _, _ in
                    closedTransfers.remove(.downloads)
                }
                .downloadActivityVisible(store, isVisible: $isDownloadActivityShown)
        #else
            outcomes(content)
        #endif
    }

    private func dismissable(
        _ message: Binding<DSToastMessage?>,
        onDismiss: @escaping () -> Void
    ) -> Binding<DSToastMessage?> {
        Binding(
            get: { message.wrappedValue },
            set: {
                message.wrappedValue = $0
                if $0 == nil {
                    onDismiss()
                }
            }
        )
    }

    private func outcomes(_ content: Content) -> some View {
        content
            .dsToast(
                dismissable($uploadMessage) { store.send(.dismissUploadToast) },
                extraBottomInset: extraBottomInset
            )
            .dsToast(
                dismissable($downloadMessage) { store.send(.dismissDownloadToast) },
                extraBottomInset: extraBottomInset
            )
            .onChange(of: store.uploadToast, initial: true) { _, toast in
                uploadMessage = toast.map(uploadToastMessage)
            }
            .dsToast(dismissable($signedOutMessage) {
                if store.signedOutNotice != nil {
                    store.send(.signedOutNoticeDismissed)
                }
            }, extraBottomInset: extraBottomInset)
            .dsToast(dismissable($saveFailedMessage) {
                if store.saveFailedNotice != nil {
                    store.send(.saveFailedNoticeDismissed)
                }
            }, extraBottomInset: extraBottomInset)
            .onChange(of: store.saveFailedNotice, initial: true) { _, notice in
                saveFailedMessage = notice.map { DSToastMessage(icon: IconKit.errorFill, text: $0) }
            }
            .onChange(of: store.downloadToast, initial: true) { _, message in
                downloadMessage = message.map(downloadToastMessage)
            }
            .onChange(of: store.signedOutNotice, initial: true) { _, notice in
                signedOutMessage = notice.map { text in
                    .failure(text, actionTitle: L10n.MacSettings.addAccount) {
                        store.send(.signedOutAddAccountTapped)
                    }
                }
            }
    }

    #if os(macOS) || os(iOS)
        private func transferBinding(
            _ queue: TransferQueue,
            _ message: Binding<DSToastMessage?>
        ) -> Binding<DSToastMessage?> {
            Binding(
                get: { message.wrappedValue },
                set: {
                    if $0 == nil, message.wrappedValue != nil {
                        closedTransfers.insert(queue)
                    }
                    message.wrappedValue = $0
                }
            )
        }

        private func transferMessage(_ queue: TransferQueue) -> DSToastMessage? {
            #if os(iOS)
                guard isRegularLayout else { return nil }
            #endif
            let titles = TransferStatusBars(store: store)
            switch queue {
            case .uploads:
                guard store.transferSheet != .uploads else { return nil }
                guard store.uploads.isActive else { return finishedUploads }
                return .transfer(
                    titles.uploadBarTitle,
                    id: queue.rawValue,
                    icon: queue.icon,
                    transfer: .init(
                        .init(
                            fraction: store.uploads.overallProgress,
                            fileName: store.uploads.currentJob?.fileName,
                            timeLeft: DownloadProgressText.timeLeft(
                                store.uploads.estimatedSecondsRemaining,
                                locale: locale
                            ),
                            hasFailures: store.uploads.failedCount > 0
                        ),
                        cancelTitle: queue.cancelTitle,
                        cancel: { store.send(.uploads(.cancelAllTapped)) }
                    ),
                    action: (L10n.Menu.showAll, {
                        closedTransfers.remove(.uploads)
                        store.send(.transferSheetPresented(.uploads))
                    })
                )
            case .downloads:
                guard isDownloadActivityShown else { return nil }
                let activity = DownloadActivity(store: store, locale: locale)
                return activity.notification { closedTransfers.remove(.downloads) } ?? finishedDownloads(activity)
            }
        }

        private var finishedUploads: DSToastMessage? {
            #if os(iOS)
                let count = store.uploads.failedCount
                guard count > 0 else { return nil }
                return .transfer(
                    count == 1 ? L10n.Uploads.barFailedOne : L10n.Uploads.barFailedMany(count),
                    id: TransferQueue.uploads.rawValue,
                    icon: TransferQueue.uploads.icon,
                    transfer: .init(
                        .init(fraction: nil, fileName: nil, timeLeft: nil, hasFailures: true),
                        phase: .finished,
                        cancelTitle: L10n.Common.clear,
                        cancel: { store.send(.uploads(.clearFinishedTapped), animation: DSMotion.stateFade) }
                    ),
                    action: (
                        L10n.Common.retry,
                        { store.send(.uploads(.retryAllFailedTapped), animation: DSMotion.stateFade) }
                    )
                )
            #else
                return nil
            #endif
        }

        private func finishedDownloads(_ activity: DownloadActivity) -> DSToastMessage? {
            #if os(iOS)
                activity.finishedNotification()
            #else
                nil
            #endif
        }
    #endif

    private func uploadToastMessage(_ toast: MainTabFeature.UploadToast) -> DSToastMessage {
        guard let destination = toast.openDestination else { return .success(toast.message) }
        return .success(
            toast.message,
            detail: destination.split(separator: "/").last.map(String.init),
            actionTitle: L10n.Browse.open
        ) {
            store.send(.openUploadedLocation(destination))
        }
    }

    private func downloadToastMessage(_ message: String) -> DSToastMessage {
        #if os(macOS)
            if let savedURL = store.lastSavedDownloadURL {
                return .success(message, actionTitle: L10n.Browse.showInFinder) {
                    NSWorkspace.shared.activateFileViewerSelecting([savedURL])
                }
            }
        #endif
        return .success(message)
    }
}
