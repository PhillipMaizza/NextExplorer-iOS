#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Constants {
        static let rowIconSize: CGFloat = .iconMedium
        static let rowSpacing: CGFloat = .space12
        static let textSpacing: CGFloat = .space4
        static let controlSize: CGFloat = .iconSmall
    }

    struct PhoneTransferQueueSheet: View {
        let selected: TransferQueue
        let summary: String?
        let rows: [TransferQueueRow]
        let emptyIcon: Image
        let emptyMessage: String
        let emptyTitle: String
        let emptyHint: String
        let canClear: Bool
        let cancelAllTitle: String
        let canRetryFailed: Bool
        let onSelect: (TransferQueue) -> Void
        let onCancelAll: () -> Void
        let onRetryFailed: () -> Void
        let onCancel: (UUID) -> Void
        let onRetry: (UUID) -> Void
        let onClear: () -> Void
        let onClose: () -> Void
        @Environment(\.isRegularLayout) private var isRegularLayout

        var body: some View {
            if isRegularLayout {
                stack.presentationBackground(Color.regularCard)
            } else {
                stack.presentationBackground(Color.backgroundPrimary)
            }
        }

        private var stack: some View {
            NavigationStack {
                VStack(spacing: .space12) {
                    DSSegmentedControl(
                        L10n.Transfers.title,
                        options: TransferQueue.allCases,
                        selection: selected,
                        isFullWidth: true,
                        onSelect: onSelect
                    ) { $0 == .uploads ? L10n.Uploads.navigationTitle : L10n.Transfers.downloads }
                        .padding(.horizontal, .space16)
                    content
                }
                .safeAreaInset(edge: .bottom) { bulkButtons }
                .navigationTitle(L10n.Transfers.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(action: onClose) {
                            IconKit.close.foregroundStyle(Color.primaryDS)
                        }
                        .accessibilityLabel(L10n.Common.close)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(L10n.Uploads.clear, action: onClear)
                            .tint(Color.primaryDS)
                            .disabled(!canClear)
                    }
                }
            }
        }

        @ViewBuilder
        private var bulkButtons: some View {
            let hasRunning = rows.contains { $0.status.isPending }
            if hasRunning || canRetryFailed {
                VStack(spacing: .space8) {
                    if canRetryFailed {
                        Button(L10n.Transfers.retryAllFailed, action: onRetryFailed)
                            .buttonStyle(.ds(.primary, width: .full))
                    }
                    if hasRunning {
                        Button(cancelAllTitle, action: onCancelAll)
                            .buttonStyle(.ds(.destructiveText, width: .full))
                    }
                }
                .padding(.horizontal, .space16)
                .padding(.vertical, .space8)
                .frame(maxWidth: .infinity)
                .background(isRegularLayout ? Color.regularCard : Color.backgroundPrimary)
                .overlay(alignment: .top) {
                    if !isRegularLayout {
                        DSBottomFade().offset(y: -.space24)
                    }
                }
            }
        }

        @ViewBuilder
        private var content: some View {
            if rows.isEmpty {
                if isRegularLayout {
                    padEmptyState
                } else {
                    EmptyStateView(icon: emptyIcon, message: emptyMessage)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                DSGroupedList {
                    Section {
                        ForEach(rows) { row($0) }
                    } footer: {
                        if let summary {
                            Text(summary)
                                .type(.body3(.regular), style: .secondary)
                                .monospacedDigit()
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(isRegularLayout ? Color.regularCard : Color.backgroundPrimary)
            }
        }

        private var padEmptyState: some View {
            VStack(spacing: .space12) {
                EmptyGuideTile(icon: emptyIcon, tone: .accent)
                Text(emptyTitle)
                    .type(.headline4)
                Text(emptyHint)
                    .type(.body2(.regular), style: .secondary)
                    .multilineTextAlignment(.center)
                Button(L10n.Tab.browse, action: onClose)
                    .buttonStyle(.ds(.primary))
                    .padding(.top, .space8)
            }
            .padding(.horizontal, .space32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }

        private func row(_ row: TransferQueueRow) -> some View {
            HStack(spacing: Constants.rowSpacing) {
                FileTypeIcon(kind: (row.name as NSString).pathExtension)
                    .frame(width: Constants.rowIconSize, height: Constants.rowIconSize)
                VStack(alignment: .leading, spacing: Constants.textSpacing) {
                    Text(row.name)
                        .type(.body2(.regular), style: .primaryOnSurface)
                        .lineLimit(isRegularLayout ? 2 : 1)
                        .truncationMode(.middle)
                    subtitle(row.status)
                }
                Spacer(minLength: Constants.rowSpacing)
                control(row)
            }
            .accessibilityElement(children: .combine)
            .listRowBackground(isRegularLayout ? Color.regularRow : nil)
        }

        private func textStyle(_ status: TransferQueueRow.Status) -> Typography.TextStyle {
            switch status {
            case .failed, .rejected: .error
            case .blocked: .link
            case .waiting, .running, .done: .secondary
            }
        }

        @ViewBuilder
        private func subtitle(_ status: TransferQueueRow.Status) -> some View {
            switch status {
            case .waiting, .done, .failed, .blocked, .rejected:
                if let text = status.captionText {
                    Text(text)
                        .type(.body3(.regular), style: textStyle(status))
                        .fixedSize(horizontal: false, vertical: true)
                }
            case let .running(progress, detail):
                VStack(alignment: .leading, spacing: Constants.textSpacing) {
                    DSProgressBar(value: progress)
                        .padding(.top, .space8)
                    if let detail {
                        Text(detail)
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(2)
                            .monospacedDigit()
                    }
                }
            }
        }

        @ViewBuilder
        private func control(_ row: TransferQueueRow) -> some View {
            let glyph = icon(row.status.phoneControlIcon, color: row.status.phoneControlTint)
            switch row.status.phoneAction {
            case .cancel:
                removeButton(.cancel, row: row)
            case .clear:
                removeButton(.clear, row: row)
            case .retry:
                Button { onRetry(row.id) } label: {
                    IconKit.retry
                        .resizable().scaledToFit()
                        .foregroundStyle(Color.onAccent)
                        .padding(.space4)
                        .frame(width: Constants.controlSize + .space8, height: Constants.controlSize + .space8)
                        .background(Circle().fill(Color.accent))
                        .dsMinimumHitTarget()
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(TransferRowAction.retry.label)
            case nil:
                glyph
            }
        }

        private func removeButton(_ action: TransferRowAction, row: TransferQueueRow) -> some View {
            DSCloseButton(size: .small, accessibilityLabel: action.label) { onCancel(row.id) }
        }

        private func icon(_ image: Image, color: Color, size: CGFloat = Constants.controlSize) -> some View {
            image
                .resizable().scaledToFit()
                .foregroundStyle(color)
                .frame(width: size, height: size)
        }
    }

    @MainActor
    private func queuePreview(_ rows: [TransferQueueRow]) -> some View {
        PhoneTransferQueueSheet(
            selected: .uploads,
            summary: "1,2 MB of 5,4 GB" + InspectorMetrics.separator + "3h 57m left",
            rows: rows,
            emptyIcon: IconKit.upload,
            emptyMessage: L10n.Uploads.emptyList,
            emptyTitle: L10n.Uploads.emptyTitle,
            emptyHint: L10n.Uploads.emptyHint,
            canClear: !rows.isEmpty,
            cancelAllTitle: L10n.Uploads.cancelAll,
            canRetryFailed: true,
            onSelect: { _ in },
            onCancelAll: {},
            onRetryFailed: {},
            onCancel: { _ in },
            onRetry: { _ in },
            onClear: {},
            onClose: {}
        )
    }

    #Preview("Queue") {
        queuePreview([
            TransferQueueRow(
                id: UUID(),
                name: SampleName.beachJPG,
                status: .running(progress: 0.42, detail: "1.2 MB of 2.8 MB")
            ),
            TransferQueueRow(id: UUID(), name: SampleName.photos, status: .running(progress: nil, detail: "312 MB")),
            TransferQueueRow(id: UUID(), name: "itinerary.pdf", status: .waiting),
            TransferQueueRow(id: UUID(), name: SampleName.notesText, status: .done("Uploaded")),
            TransferQueueRow(id: UUID(), name: "movie.mkv", status: .failed("The connection was lost.")),
        ])
    }

    #Preview("Empty") {
        queuePreview([])
    }
#endif
