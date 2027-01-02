import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import FilesTransfers
import Localization
import SwiftUI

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
    #endif

    func body(content: Content) -> some View {
        #if os(macOS) || os(iOS)
            outcomes(content)
                .dsToast(transferBinding(.uploads, $uploadTransfer), extraBottomInset: extraBottomInset)
                .dsToast(transferBinding(.downloads, $downloadTransfer), extraBottomInset: extraBottomInset)
                .onChange(of: transferMessage(.uploads), initial: true) { _, message in
                    uploadTransfer = store.transfers.closedTransfers.contains(.uploads) ? nil : message
                }
                .onChange(of: transferMessage(.downloads), initial: true) { _, message in
                    downloadTransfer = store.transfers.closedTransfers.contains(.downloads) ? nil : message
                }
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
                dismissable($uploadMessage) { store.send(.transfers(.uploadToastDismissed)) },
                extraBottomInset: extraBottomInset
            )
            .dsToast(
                dismissable($downloadMessage) { store.send(.transfers(.downloadToastDismissed)) },
                extraBottomInset: extraBottomInset
            )
            .onChange(of: store.transfers.uploadToast, initial: true) { _, toast in
                uploadMessage = toast.map(uploadToastMessage)
            }
            .dsToast(dismissable($signedOutMessage) {
                if !store.signedOutAccounts.isEmpty {
                    store.send(.signedOutNoticeDismissed)
                }
            }, extraBottomInset: extraBottomInset)
            .dsToast(dismissable($saveFailedMessage) {
                if store.saveFailedNotice != nil {
                    store.send(.saveFailedNoticeDismissed)
                }
            }, extraBottomInset: extraBottomInset)
            .onChange(of: store.saveFailedNotice, initial: true) { _, notice in
                saveFailedMessage = notice.map { .notice($0, reason: nil, style: .failure) }
            }
            .onChange(of: store.transfers.downloadToast, initial: true) { _, message in
                downloadMessage = message.map(downloadToastMessage)
            }
            .onChange(of: store.signedOutAccounts, initial: true) { _, accounts in
                signedOutMessage = accounts.isEmpty
                    ? nil
                    : .signedOut(accounts) {
                        store.send(.signedOutSignInButtonTapped)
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
                        store.send(.transfers(.transferToastClosed(queue)))
                    }
                    message.wrappedValue = $0
                }
            )
        }

        private func transferMessage(_ queue: TransferQueue) -> DSToastMessage? {
            #if os(iOS)
                let isRegularLayout = isRegularLayout
            #else
                let isRegularLayout = true
            #endif
            guard let message = store.state.transferMessage(queue, isRegularLayout: isRegularLayout) else { return nil }
            switch queue {
            case .uploads:
                guard message == .running else { return finishedUploads }
                return .transfer(
                    store.uploads.barTitle,
                    id: queue.rawValue,
                    icon: queue.icon,
                    transfer: .init(
                        .init(
                            fraction: store.uploads.overallProgress,
                            fileName: store.uploads.barDetail(locale: locale),
                            timeLeft: DownloadProgressText.timeLeft(
                                store.uploads.estimatedSecondsRemaining,
                                locale: locale
                            )
                        ),
                        cancelTitle: queue.cancelTitle,
                        cancel: { store.send(.uploads(.cancelAllButtonTapped)) }
                    ),
                    action: (L10n.Menu.showAll, { store.send(.transfers(.transferToastShowAllButtonTapped(.uploads))) })
                )
            case .downloads:
                let activity = DownloadActivity(store: store, locale: locale)
                return message == .running ? activity.notification() : finishedDownloads(activity)
            }
        }

        private var finishedUploads: DSToastMessage? {
            #if os(iOS)
                let count = store.uploads.failedCount
                guard count > 0 else { return nil }
                return TransferQueue.uploads.finishedToast(
                    TransferFailureText.uploads(count),
                    clear: { store.send(.uploads(.clearFinishedButtonTapped), animation: DSMotion.stateFade) },
                    retry: { store.send(.uploads(.retryAllFailedButtonTapped), animation: DSMotion.stateFade) }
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

    private func uploadToastMessage(_ toast: TransfersFeature.UploadToast) -> DSToastMessage {
        guard let destination = toast.openDestination else { return .success(toast.message) }
        return .success(
            toast.message,
            detail: destination.split(separator: "/").last.map(String.init),
            actionTitle: L10n.Browse.open
        ) {
            store.send(.transfers(.uploadToastOpenButtonTapped(destination)))
        }
    }

    private func downloadToastMessage(_ message: String) -> DSToastMessage {
        #if os(macOS)
            if store.transfers.lastSavedDownloadURL != nil {
                return .success(message, actionTitle: L10n.Browse.showInFinder) {
                    store.send(.transfers(.savedDownloadRevealButtonTapped))
                }
            }
        #endif
        return .success(message)
    }
}

private extension DSToastMessage {
    static func signedOut(_ accounts: [AccountSummary], signIn: @escaping () -> Void) -> DSToastMessage {
        let hosts = Set(accounts.map(\.serverHost)).sorted()
        return .notice(
            L10n.Error.accountsSignedOut(accounts.map(\.displayName).formatted(.list(type: .and))),
            reason: L10n.Error.accountsSignedOutHint(hosts.formatted(.list(type: .and))),
            style: .warning,
            actionTitle: L10n.Lock.signIn,
            action: signIn
        )
    }
}
