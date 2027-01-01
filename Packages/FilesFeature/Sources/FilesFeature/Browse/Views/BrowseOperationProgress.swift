import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesTransfers
import Localization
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
            let operation = state.pendingTransferRetry?.operation ?? .copy
            self.init(
                title: operation.progressTitle,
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
}

/// The running bulk delete, copy or move, shown the way downloads are: a floating pill above the tab bar
/// on iOS, a toast card on the Mac, each with Cancel.
struct BrowseOperationProgress: ViewModifier {
    /// An operation shorter than this never shows the bar, so a quick one does not flash it.
    private static let showDelay: Duration = .milliseconds(700)

    let store: StoreOf<BrowseFeature>
    /// What the floating pill clears at the bottom (the tab bar, a path bar).
    let bottomInset: CGFloat
    /// Only the frontmost surface shows it, the list or the preview cover over it.
    let isEnabled: Bool
    @State private var reveal = Reveal.hidden
    @Environment(\.isRegularLayout) private var isRegularLayout

    private enum Reveal {
        case hidden
        case shown
        case closed
    }

    private var running: BrowseRunningOperation? {
        BrowseRunningOperation(store.state)
    }

    private var visibleRun: BrowseRunningOperation? {
        isEnabled && reveal == .shown ? running : nil
    }

    private func toastMessage(_ run: BrowseRunningOperation) -> DSToastMessage {
        .transfer(
            run.title,
            id: run.title,
            icon: run.icon,
            transfer: .init(
                .init(fraction: run.progress, fileName: nil, timeLeft: nil),
                cancelTitle: L10n.Common.cancel,
                cancel: { store.send(run.cancelAction) }
            )
        )
    }

    private var toastBinding: Binding<DSToastMessage?> {
        Binding(
            get: { visibleRun.map(toastMessage) },
            set: {
                if $0 == nil {
                    reveal = .closed
                }
            }
        )
    }

    func body(content: Content) -> some View {
        placed(content)
            .task(id: running != nil) {
                guard running != nil else {
                    reveal = .hidden
                    return
                }
                try? await Task.sleep(for: Self.showDelay)
                guard !Task.isCancelled, running != nil else { return }
                reveal = .shown
            }
    }

    @ViewBuilder
    private func placed(_ content: Content) -> some View {
        #if os(iOS)
            if isRegularLayout {
                content.dsToast(toastBinding, extraBottomInset: bottomInset)
            } else {
                pillPlaced(content)
            }
        #elseif os(macOS)
            content.dsToast(toastBinding, extraBottomInset: bottomInset)
        #endif
    }

    #if os(iOS)
        private func pillPlaced(_ content: Content) -> some View {
            content
                .overlay(alignment: .bottom) {
                    if let run = visibleRun {
                        BrowseOperationPill(run: run) { store.send(run.cancelAction) }
                            .padding(.horizontal, .space16)
                            .padding(.bottom, bottomInset + .space8)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(DSMotion.stateFade, value: visibleRun != nil)
        }
    #endif
}

#if os(iOS)
    struct BrowseOperationPill: View {
        let run: BrowseRunningOperation
        let onCancel: () -> Void

        var body: some View {
            TransferProgressBar(
                icon: run.icon,
                title: run.title,
                progress: run.progress,
                detail: run.progress.formatted(.percent.precision(.fractionLength(0))),
                cancelLabel: L10n.Common.cancel,
                onTap: {},
                onCancelAll: onCancel
            )
        }
    }

    #Preview("Delete pill, running") {
        BrowseOperationPill(run: .previewDelete(0.4)) {}
            .padding()
    }

    #Preview("Copy pill, starting") {
        BrowseOperationPill(run: .previewCopy(0)) {}
            .padding()
    }

    #Preview("Move pill, running") {
        BrowseOperationPill(run: .previewMove(0.7)) {}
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
