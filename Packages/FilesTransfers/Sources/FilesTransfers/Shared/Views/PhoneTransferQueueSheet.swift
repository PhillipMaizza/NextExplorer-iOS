#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Constants {
        static let rowIconSize: CGFloat = .size32
        static let rowSpacing: CGFloat = .space12
        static let textSpacing: CGFloat = .space4
        static let controlSize: CGFloat = .size16
    }

    struct PhoneTransferQueueSheet: View {
        let selected: TransferQueue
        let total: TransferQueueTotal?
        let rows: [TransferQueueRow]
        let emptyIcon: Image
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
        let onRemedy: (TransferRemedy) -> Void
        let onClear: () -> Void
        let onClose: () -> Void
        @Environment(\.isRegularLayout) private var isRegularLayout

        var body: some View {
            stack.presentationBackground(surface)
        }

        private var surface: Color {
            isRegularLayout ? .regularCard : .sheetBackground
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
                        .padding(.top, isRegularLayout ? .space16 : .zero)
                    notes
                    content
                }
                .safeAreaInset(edge: .bottom) { bulkButtons }
                .navigationTitle(L10n.Transfers.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(L10n.Uploads.clear, action: onClear)
                            .tint(Color.primaryDS)
                            .disabled(!canClear)
                    }
                    DismissToolbarItem(L10n.Common.close, action: onClose)
                }
            }
        }

        @ViewBuilder
        private var bulkButtons: some View {
            let hasRunning = rows.contains { $0.status.isPending }
            if hasRunning || canRetryFailed {
                VStack(spacing: .space8) {
                    if hasRunning, let total {
                        totalProgress(total)
                    }
                    if canRetryFailed {
                        Button(L10n.Transfers.retryAllFailed, action: onRetryFailed)
                            .buttonStyle(.ds(.primary, width: .full))
                    }
                    if hasRunning {
                        Button(cancelAllTitle, role: .destructive, action: onCancelAll)
                            .buttonStyle(.ds(.secondary, width: .full))
                    }
                }
                .padding(.horizontal, .space16)
                .padding(.vertical, .space8)
                .frame(maxWidth: .infinity)
                .background(surface)
                .overlay(alignment: .top) {
                    if !isRegularLayout {
                        DSBottomFade(color: surface).offset(y: -.space24)
                    }
                }
            }
        }

        private func totalProgress(_ total: TransferQueueTotal) -> some View {
            VStack(alignment: .leading, spacing: .space8) {
                Text(total.text)
                    .type(.body3(.regular), style: .secondary)
                    .monospacedDigit()
                DSProgressBar(value: total.fraction)
            }
            .padding(.horizontal, .space4)
            .padding(.bottom, .space8)
            .accessibilityElement(children: .combine)
        }

        @ViewBuilder
        private var notes: some View {
            let notes = rows.notes
            Group {
                if notes.count > 1 {
                    TransferNotesCard(title: selected.problemsTitle(notes.count), notes: notes, onRemedy: onRemedy)
                } else if let note = notes.first {
                    DSNote(note.message, kind: .error, actionTitle: note.remedy.buttonTitle) { onRemedy(note.remedy) }
                }
            }
            .padding(.horizontal, .space16)
        }

        @ViewBuilder
        private var content: some View {
            if rows.isEmpty {
                if isRegularLayout {
                    padEmptyState
                } else {
                    EmptyGuide(title: emptyTitle) {
                        EmptyGuideTile(icon: emptyIcon)
                    } detail: {
                        GuideBody(emptyHint)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                DSGroupedList {
                    Section {
                        ForEach(rows) { row($0) }
                    }
                }
                .listStyle(.insetGrouped)
                .contentMargins(.top, .space4, for: .scrollContent)
                .scrollContentBackground(.hidden)
                .background(surface)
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
                picture(row)
                VStack(alignment: .leading, spacing: Constants.textSpacing) {
                    Text(row.name)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(isRegularLayout ? 2 : 3)
                        .truncationMode(.middle)
                    subtitle(row)
                }
                Spacer(minLength: Constants.rowSpacing)
                control(row)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(row.name)
            .accessibilityValue(row.spokenStatus)
            .accessibilityActions { spokenActions(row) }
            .listRowBackground(isRegularLayout ? Color.regularRow : Color.backgroundSecondary)
        }

        @ViewBuilder
        private func picture(_ row: TransferQueueRow) -> some View {
            if let file = row.file {
                PickedFilePicture(file: file, size: Constants.rowIconSize) { FileTypeIcon(kind: $0) }
            } else {
                FileTypeIcon(kind: (row.name as NSString).pathExtension)
                    .frame(width: Constants.rowIconSize, height: Constants.rowIconSize)
            }
        }

        @ViewBuilder
        private func spokenActions(_ row: TransferQueueRow) -> some View {
            if case let .blocked(_, remedy) = row.status, let title = remedy.buttonTitle {
                Button(title) { onRemedy(remedy) }
            }
            ForEach(row.status.phoneActions, id: \.self) { action in
                Button(action.label) {
                    switch action {
                    case .cancel, .clear: onCancel(row.id)
                    case .retry: onRetry(row.id)
                    }
                }
            }
        }

        private func textStyle(_ status: TransferQueueRow.Status) -> Typography.TextStyle {
            switch status {
            case .failed, .rejected, .blocked: .error
            case .waiting, .running, .done: .secondary
            }
        }

        @ViewBuilder
        private func subtitle(_ row: TransferQueueRow) -> some View {
            switch row.status {
            case .waiting, .done, .failed, .blocked, .rejected:
                if let text = row.shownCaption(in: selected) {
                    Text(text)
                        .type(.body3(.regular), style: textStyle(row.status))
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
            if row.note == nil, case let .blocked(_, remedy) = row.status, let title = remedy.buttonTitle {
                HStack(spacing: .space12) {
                    Button(title) { onRemedy(remedy) }
                        .buttonStyle(.ds(.secondary, size: .small))
                        .fixedSize()
                    removeButton(.clear, row: row)
                }
            } else if row.status.phoneActions.isEmpty {
                IconKit.checkmarkCircleFill
                    .iconFrame(Constants.controlSize)
                    .foregroundStyle(Color.positive)
            } else {
                HStack(spacing: .space12) {
                    ForEach(row.status.phoneActions, id: \.self) { queueControl($0, row: row) }
                }
            }
        }

        @ViewBuilder
        private func queueControl(_ action: TransferRowAction, row: TransferQueueRow) -> some View {
            switch action {
            case .cancel, .clear:
                removeButton(action, row: row)
            case .retry:
                Button { onRetry(row.id) } label: {
                    IconKit.retry
                        .resizable().scaledToFit()
                        .foregroundStyle(Color.accentText)
                        .padding(.space4)
                        .frame(width: Constants.controlSize + .space8, height: Constants.controlSize + .space8)
                        .background(Circle().fill(Color.buttonFill))
                        .dsMinimumHitTarget()
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(action.label)
            }
        }

        private func removeButton(_ action: TransferRowAction, row: TransferQueueRow) -> some View {
            DSCloseButton(size: .small, accessibilityLabel: action.label) { onCancel(row.id) }
        }
    }

    @MainActor
    private func queuePreview(_ rows: [TransferQueueRow]) -> some View {
        PhoneTransferQueueSheet(
            selected: .uploads,
            total: TransferQueueTotal(
                text: "1,2 MB of 5,4 GB" + InspectorMetrics.separator + "3h 57m left",
                fraction: 0.3
            ),
            rows: rows,
            emptyIcon: IconKit.upload,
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
            onRemedy: { _ in },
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

    #Preview("Blocked") {
        queuePreview([
            TransferQueueRow(
                id: UUID(),
                name: SampleName.beachJPG,
                status: .blocked(L10n.EmptyGuide.localNetworkBlocked, .openSettings)
            ),
            TransferQueueRow(
                id: UUID(),
                name: SampleName.photos,
                status: .blocked(L10n.Error.serverCertificateNotTrusted, .fixCertificate)
            ),
        ])
    }

    #Preview("Empty") {
        queuePreview([])
    }
#endif
