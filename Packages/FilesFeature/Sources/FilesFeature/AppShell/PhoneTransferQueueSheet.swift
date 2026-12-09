#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let rowIconSize: CGFloat = .iconMedium
        static let rowSpacing: CGFloat = .space12
        static let textSpacing: CGFloat = .space4
        static let controlSize: CGFloat = .iconSmall
        static let progressWidth: CGFloat = 96
    }

    struct PhoneTransferQueueSheet: View {
        let title: String
        let rows: [TransferQueueRow]
        let emptyIcon: Image
        let emptyMessage: String
        let emptyTitle: String
        let emptyHint: String
        let canClear: Bool
        let onCancel: (UUID) -> Void
        let onRetry: (UUID) -> Void
        let onClear: () -> Void
        let onClose: () -> Void
        @Environment(\.isRegularLayout) private var isRegularLayout

        var body: some View {
            if isRegularLayout {
                stack.presentationBackground(Color.regularCard)
            } else {
                stack
            }
        }

        private var stack: some View {
            NavigationStack {
                content
                    .navigationTitle(title)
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
        private var content: some View {
            if rows.isEmpty {
                if isRegularLayout {
                    padEmptyState
                } else {
                    EmptyStateView(icon: emptyIcon, message: emptyMessage)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                DSGroupedList(rows) { row($0) }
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
                    .buttonStyle(.regularDS(.primary))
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
        }

        private func textStyle(_ status: TransferQueueRow.Status) -> Typography.TextStyle {
            if case .failed = status {
                .error
            } else {
                .secondary
            }
        }

        @ViewBuilder
        private func subtitle(_ status: TransferQueueRow.Status) -> some View {
            switch status {
            case .waiting, .done, .failed:
                if let text = status.captionText {
                    Text(text).type(.body3(.regular), style: textStyle(status)).lineLimit(1)
                }
            case let .running(progress, detail):
                VStack(alignment: .leading, spacing: Constants.textSpacing) {
                    Group {
                        if let progress {
                            ProgressView(value: progress).tint(Color.positive)
                        } else {
                            IndeterminateProgressBar()
                        }
                    }
                    .frame(width: isRegularLayout ? nil : Constants.progressWidth)
                    .padding(.top, isRegularLayout ? .space8 : .zero)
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
                Button { onCancel(row.id) } label: {
                    icon(
                        row.status.phoneControlIcon,
                        color: row.status.phoneControlTint,
                        size: Constants.controlSize + .space8
                    )
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(TransferRowAction.cancel.label)
            case .retry:
                Button { onRetry(row.id) } label: {
                    IconKit.retry
                        .resizable().scaledToFit()
                        .foregroundStyle(Color.onAccent)
                        .padding(.space4)
                        .frame(width: Constants.controlSize + .space8, height: Constants.controlSize + .space8)
                        .background(Circle().fill(Color.accent))
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(TransferRowAction.retry.label)
            case .clear, nil:
                glyph
            }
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
            title: L10n.Uploads.navigationTitle,
            rows: rows,
            emptyIcon: IconKit.upload,
            emptyMessage: L10n.Uploads.emptyList,
            emptyTitle: L10n.Uploads.emptyTitle,
            emptyHint: L10n.Uploads.emptyHint,
            canClear: !rows.isEmpty,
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
