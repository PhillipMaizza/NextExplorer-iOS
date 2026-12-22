#if os(macOS)
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    public enum MacTransferQueueMetrics {
        public static let width: CGFloat = 640
    }

    private enum Metrics {
        static let listHeight: CGFloat = 300
        static let listMaxHeight: CGFloat = 420
        static let headerTile: CGFloat = .size40
        static let tileSize: CGFloat = .size32
        static let rowGlyph: CGFloat = .size20
        static let rowHitSize: CGFloat = 22
    }

    struct MacTransferQueueSheet: View {
        let icon: Image
        let title: String
        let summary: TransferQueueSummary
        let progress: Double?
        let rows: [TransferQueueRow]
        let emptyMessage: String
        let canClear: Bool
        let canRetryFailed: Bool
        let onCancel: (UUID) -> Void
        let onRetry: (UUID) -> Void
        let onUploadMore: (() -> Void)?
        let onRetryFailed: () -> Void
        let onClear: () -> Void
        let isMinimizable: Bool
        let onClose: () -> Void

        @State private var contentHeight: CGFloat = .zero
        @FocusState private var isFocused: Bool

        private var progressState: DSProgressState {
            if rows.contains(where: \.status.isUnfinished) { return .running }
            return summary.failure == nil ? .done : .failed
        }

        var body: some View {
            VStack(alignment: .leading, spacing: .space24) {
                header
                list
                footer
            }
            .padding(.space24)
            .frame(width: MacTransferQueueMetrics.width)
            .background(Color.regularField, in: panelShape)
            .clipShape(panelShape)
            .overlay(panelShape.strokeBorder(Color.regularLine))
            .shadow(
                color: .black.opacity(MacPeekMetrics.shadowOpacity),
                radius: MacPeekMetrics.shadowRadius,
                y: MacPeekMetrics.shadowOffset
            )
            .regularKeyFocus($isFocused)
            .onAppear { isFocused = true }
            .onExitCommand(perform: onClose)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityLabel(title)
        }

        private var header: some View {
            VStack(alignment: .leading, spacing: .space12) {
                HStack(alignment: .center, spacing: .space12) {
                    EmptyGuideTile(icon: icon, size: Metrics.headerTile)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(title).type(.headline4)
                        if !rows.isEmpty {
                            summaryLine
                        }
                    }
                    Spacer(minLength: .zero)
                    DSIconButton(
                        isMinimizable ? IconKit.minimize : IconKit.close,
                        label: isMinimizable ? L10n.Common.minimize : L10n.Common.close,
                        size: .compact,
                        action: onClose
                    )
                }
                if let progress {
                    RegularProgressBar(value: progress, state: progressState)
                }
            }
        }

        private var summaryLine: some View {
            HStack(alignment: .firstTextBaseline, spacing: .zero) {
                Text(summary.done)
                    .type(.body3(.regular), style: .secondary)
                if let failure = summary.failure {
                    if !summary.done.isEmpty {
                        Text(InspectorMetrics.separator)
                            .type(.body3(.regular), style: .secondary)
                    }
                    DSNote(failure, kind: .error, surface: .text)
                }
                if let timeLeft = summary.timeLeft {
                    Text(InspectorMetrics.separator + timeLeft)
                        .type(.body3(.regular), style: .secondary)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
        }

        @ViewBuilder
        private var list: some View {
            if rows.isEmpty {
                Text(emptyMessage)
                    .type(.body2(.regular), style: .secondary)
                    .frame(maxWidth: .infinity, minHeight: Metrics.listHeight)
            } else {
                ScrollView {
                    VStack(spacing: .zero) {
                        ForEach(rows) { row in
                            rowView(row)
                                .overlay(alignment: .top) {
                                    if row.id != rows.first?.id {
                                        Divider().overlay(Color.regularLine)
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, .space12)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                        contentHeight = max(contentHeight, $0)
                    }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(contentHeight, Metrics.listMaxHeight))
                .background(Color.regularChromeButton, in: listShape)
                .overlay(listShape.strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline))
            }
        }

        private var panelShape: RoundedRectangle {
            RoundedRectangle(cornerRadius: MacPeekMetrics.radius, style: .continuous)
        }

        private var listShape: RoundedRectangle {
            RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
        }

        private var footer: some View {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: .space8) {
                    leadingButtons
                    Spacer(minLength: .space8)
                    trailingButtons
                }
                VStack(alignment: .trailing, spacing: .space8) {
                    HStack(spacing: .space8) {
                        leadingButtons
                        Spacer(minLength: .zero)
                    }
                    HStack(spacing: .space8) { trailingButtons }
                }
            }
        }

        @ViewBuilder
        private var leadingButtons: some View {
            if let onUploadMore {
                Button(action: onUploadMore) {
                    HStack(spacing: .space4) {
                        IconKit.upload.iconFrame(ActionMenuMetrics.iconSize)
                        Text(L10n.Uploads.uploadMore)
                    }
                }
                .buttonStyle(.regularDS(.secondary))
                .fixedSize()
            }
            if canRetryFailed {
                Button(L10n.Common.retryFailed, action: onRetryFailed)
                    .buttonStyle(.regularDS(.secondary))
                    .fixedSize()
            }
        }

        @ViewBuilder
        private var trailingButtons: some View {
            Button(L10n.Common.clearFinished, action: onClear)
                .buttonStyle(.regularDS(.secondary))
                .disabled(!canClear)
                .fixedSize()
            Button(L10n.Common.done, action: onClose)
                .buttonStyle(.regularDS(.primary))
                .keyboardShortcut(.defaultAction)
                .fixedSize()
        }

        @ViewBuilder
        private func statusDetail(_ status: TransferQueueRow.Status) -> some View {
            switch status {
            case let .running(progress, _):
                RegularProgressBar(value: progress)
                    .padding(.top, .space4)
            case let .failed(message):
                DSNote(message, kind: .error, surface: .text)
                    .lineLimit(2)
                    .help(message)
            case let .blocked(message):
                DSNote(message, kind: .info, surface: .text)
                    .lineLimit(2)
                    .help(message)
            case .waiting, .done:
                EmptyView()
            }
        }

        private func rowView(_ row: TransferQueueRow) -> some View {
            HStack(spacing: .space12) {
                FileTypeIcon(kind: row.name.fileKind)
                    .frame(width: Metrics.tileSize, height: Metrics.tileSize)
                VStack(alignment: .leading, spacing: .space4) {
                    HStack(alignment: .firstTextBaseline, spacing: .space16) {
                        HStack(alignment: .firstTextBaseline, spacing: .space4) {
                            Text(row.name)
                                .type(.body2(.semibold))
                                .foregroundStyle(row.status.nameTint)
                                .lineLimit(2)
                                .truncationMode(.middle)
                            statusBadge(row.status)
                        }
                        if case let .running(progress, detail) = row.status {
                            Spacer(minLength: .zero)
                            RegularTransferProgressLabel(timeLeft: detail, fraction: progress)
                        }
                    }
                    if let subtitle = row.subtitle {
                        Text(subtitle)
                            .type(.body3(.regular), style: .secondary)
                            .monospacedDigit()
                    }
                    statusDetail(row.status)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                trailingButton(row)
            }
            .padding(.vertical, .space12)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(row.name)
        }

        @ViewBuilder
        private func statusBadge(_ status: TransferQueueRow.Status) -> some View {
            if let badge = status.badge {
                Text(badge.icon)
                    .type(.body3(.regular))
                    .foregroundStyle(badge.tint)
                    .accessibilityLabel(badge.label ?? "")
                    .accessibilityHidden(badge.label == nil)
            }
        }

        private func trailingButton(_ row: TransferQueueRow) -> some View {
            HStack(spacing: .space4) {
                ForEach(row.status.macActions, id: \.self) { action in
                    actionButton(action, row: row)
                }
            }
        }

        @ViewBuilder
        private func actionButton(_ action: TransferRowAction, row: TransferQueueRow) -> some View {
            switch action {
            case .cancel, .clear:
                DSIconButton(action.macIcon, label: action.label, size: .tiny, tint: action.macTint) {
                    onCancel(row.id)
                }
            case .retry:
                rowCircleButton(action.macIcon, tint: action.macTint, label: action.label) {
                    onRetry(row.id)
                }
            }
        }

        private func rowCircleButton(
            _ icon: Image,
            tint: Color,
            label: String,
            action: @escaping () -> Void
        ) -> some View {
            Button(action: action) {
                icon
                    .resizable()
                    .scaledToFit()
                    .fontWeight(.bold)
                    .frame(width: Metrics.rowGlyph, height: Metrics.rowGlyph)
                    .foregroundStyle(tint)
                    .frame(width: Metrics.rowHitSize, height: Metrics.rowHitSize)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabelWithTooltip(label)
        }
    }

    @MainActor
    private func queuePreview(_ rows: [TransferQueueRow], failure: String? = "1 upload failed") -> some View {
        MacTransferQueueSheet(
            icon: IconKit.upload,
            title: "Uploads",
            summary: TransferQueueSummary(done: "1 of 4 uploaded", failure: failure, timeLeft: "40s left"),
            progress: rows.isEmpty ? nil : 0.4,
            rows: rows,
            emptyMessage: "No uploads",
            canClear: !rows.isEmpty,
            canRetryFailed: failure != nil,
            onCancel: { _ in },
            onRetry: { _ in },
            onUploadMore: {},
            onRetryFailed: {},
            onClear: {},
            isMinimizable: !rows.isEmpty,
            onClose: {}
        )
        .padding(.space40)
    }

    #Preview("Queue") {
        queuePreview([
            TransferQueueRow(
                id: UUID(),
                name: SampleName.notesText,
                status: .done(SampleName.projects),
                subtitle: "2 KB"
            ),
            TransferQueueRow(
                id: UUID(),
                name: SampleName.beachJPG,
                status: .running(progress: 0.42, detail: "12s left"),
                subtitle: "4.2 MB"
            ),
            TransferQueueRow(id: UUID(), name: "itinerary.pdf", status: .waiting),
            TransferQueueRow(id: UUID(), name: "movie.mkv", status: .failed("The connection was lost.")),
        ])
    }

    #Preview("Empty") {
        queuePreview([])
    }

    #Preview("Light, no failures") {
        queuePreview([
            TransferQueueRow(id: UUID(), name: SampleName.budgetXLSX, status: .done(SampleName.projects)),
            TransferQueueRow(
                id: UUID(),
                name: "logo-final.png",
                status: .running(progress: 0.65, detail: nil)
            ),
        ], failure: nil)
            .preferredColorScheme(.light)
    }
#endif
