import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesTransfers
import Localization
import NXTSwiftUI
import SwiftUI

/// What the bar shows for the running bulk delete, copy or move.
struct BrowseRunningOperation {
    let title: String
    let icon: Image
    let progress: Double
    let cancelAction: BrowseFeature.Action

    init?(_ state: BrowseFeature.State) {
        if let progress = state.bulkDeleteProgress {
            self.init(
                title: L10n.Browse.progressDeleting,
                icon: IconKit.delete,
                progress: progress,
                cancelAction: .bulkDeleteCancelButtonTapped
            )
        } else if let progress = state.transferProgress {
            let retry = state.pendingTransferRetry
            let operation = retry?.operation ?? .copy
            self.init(
                title: operation.progressTitle(for: retry?.items ?? []),
                icon: operation.progressIcon,
                progress: progress,
                cancelAction: .transfer(.transferCancelButtonTapped)
            )
        } else {
            return nil
        }
    }

    init(title: String, icon: Image, progress: Double, cancelAction: BrowseFeature.Action) {
        self.title = title
        self.icon = icon
        self.progress = progress
        self.cancelAction = cancelAction
    }

    func toastMessage(cancel: @escaping () -> Void) -> DSToastMessage {
        .transfer(
            title,
            id: title,
            icon: icon,
            transfer: .init(
                .init(fraction: progress, fileName: nil, timeLeft: nil),
                cancelTitle: L10n.Common.cancel,
                cancel: cancel
            )
        )
    }
}

/// The running bulk delete, copy or move, shown the way downloads are: a floating card above the tab bar
/// on iOS, a toast card on the Mac, each with Cancel.
struct BrowseOperationProgress: ViewModifier {
    let store: StoreOf<BrowseFeature>
    /// What the floating card clears at the bottom (the tab bar, a path bar).
    let bottomInset: CGFloat
    /// Only the frontmost surface shows it, the list or the preview cover over it.
    let isEnabled: Bool
    var placement = DSToastPlacement.screen
    @State private var reveal = Store(initialState: BrowseOperationRevealFeature.State()) {
        BrowseOperationRevealFeature()
    }

    private var running: BrowseRunningOperation? {
        BrowseRunningOperation(store.state)
    }

    private var visibleRun: BrowseRunningOperation? {
        isEnabled && reveal.phase == .shown ? running : nil
    }

    private var toastBinding: Binding<DSToastMessage?> {
        .presented(
            visibleRun.map { run in run.toastMessage { store.send(run.cancelAction) } },
            onDismiss: { reveal.send(.toastDismissed) }
        )
    }

    func body(content: Content) -> some View {
        placed(content)
            .onChange(of: running != nil, initial: true) { _, isRunning in reveal.send(.runningChanged(isRunning)) }
    }

    private func placed(_ content: Content) -> some View {
        content.dsToast(toastBinding, extraBottomInset: bottomInset, placement: placement)
    }
}

#if os(iOS)
    #Preview("Delete, running") {
        DSNoticeCard(BrowseRunningOperation.previewDelete(0.4).toastMessage {}, onAction: {}, onClose: {})
            .padding()
    }

    #Preview("Copy, starting") {
        DSNoticeCard(BrowseRunningOperation.previewCopy(0).toastMessage {}, onAction: {}, onClose: {})
            .padding()
    }

    #Preview("Move, running") {
        DSNoticeCard(BrowseRunningOperation.previewMove(0.7).toastMessage {}, onAction: {}, onClose: {})
            .padding()
    }
#endif

extension BrowseRunningOperation {
    static func previewDelete(_ progress: Double) -> Self {
        Self(
            title: L10n.Browse.progressDeleting,
            icon: IconKit.delete,
            progress: progress,
            cancelAction: .bulkDeleteCancelButtonTapped
        )
    }

    static func previewCopy(_ progress: Double) -> Self {
        Self(
            title: L10n.Browse.progressCopying,
            icon: IconKit.copy,
            progress: progress,
            cancelAction: .transfer(.transferCancelButtonTapped)
        )
    }

    static func previewMove(_ progress: Double) -> Self {
        Self(
            title: L10n.Browse.progressMoving,
            icon: IconKit.move,
            progress: progress,
            cancelAction: .transfer(.transferCancelButtonTapped)
        )
    }
}
