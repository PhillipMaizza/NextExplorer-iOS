#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Constants {
        static let panelWidth: CGFloat = .dialogWidthMedium
        static let panelListHeight: CGFloat = 320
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
        @State private var rowsHeight: CGFloat = .zero

        var body: some View {
            if isRegularLayout {
                panel
            } else {
                stack.presentationBackground(Color.sheetBackground)
            }
        }

        private var panel: some View {
            VStack(alignment: .leading, spacing: .space16) {
                Text(L10n.Transfers.title)
                    .type(.headline4)
                    .accessibilityAddTraits(.isHeader)
                queuePicker
                notes
                if rows.isEmpty {
                    panelEmptyState
                } else {
                    panelRows
                    if hasRunning, rows.count > 1, let total {
                        totalProgress(total)
                    }
                    panelButtons
                }
            }
            .padding(.space16)
            .frame(width: Constants.panelWidth)
        }

        private var panelRows: some View {
            ScrollView {
                VStack(spacing: .zero) {
                    ForEach(rows) { item in
                        queueRow(item)
                            .padding(.space12)
                            .overlay(alignment: .top) {
                                if item.id != rows.first?.id {
                                    Divider().padding(.horizontal, .space12)
                                }
                            }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(rowsHeight, Constants.panelListHeight))
            .regularInsetBackground(RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
        }

        private var panelButtons: some View {
            HStack(spacing: .space8) {
                Button(L10n.Uploads.clear, action: onClear)
                    .buttonStyle(.ds(.secondary, size: .small))
                    .disabled(!canClear)
                Spacer(minLength: .space8)
                if hasRunning {
                    Button(cancelAllTitle, role: .destructive, action: onCancelAll)
                        .buttonStyle(.ds(.secondary, size: .small))
                }
                if canRetryFailed {
                    Button(L10n.Transfers.retryAllFailed, action: onRetryFailed)
                        .buttonStyle(.ds(.primary, size: .small))
                }
            }
        }

        private var hasRunning: Bool {
            rows.contains { $0.status.isPending }
        }

        private var queuePicker: some View {
            DSSegmentedControl(
                L10n.Transfers.title,
                options: TransferQueue.allCases,
                selection: selected,
                isFullWidth: true,
                onSelect: onSelect
            ) {
                switch $0 {
                case .uploads: L10n.Uploads.navigationTitle
                case .downloads: L10n.Transfers.downloads
                }
            }
        }

        private var stack: some View {
            NavigationStack {
                VStack(spacing: .space12) {
                    queuePicker
                        .padding(.horizontal, .space16)
                    notes
                        .padding(.horizontal, .space16)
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

        private func queueRow(_ row: TransferQueueRow) -> some View {
            TransferQueueRowView(
                row: row,
                queue: selected,
                onCancel: { onCancel(row.id) },
                onRetry: { onRetry(row.id) },
                onRemedy: onRemedy
            )
        }

        @ViewBuilder
        private var bulkButtons: some View {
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
                .background(Color.sheetBackground)
                .overlay(alignment: .top) {
                    DSBottomFade(color: .sheetBackground).offset(y: -.space24)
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
            if notes.count > 1 {
                TransferNotesCard(title: selected.problemsTitle(notes.count), notes: notes, onRemedy: onRemedy)
            } else if let note = notes.first {
                DSNote(note.message, kind: .error, actionTitle: note.remedy.buttonTitle) { onRemedy(note.remedy) }
            }
        }

        @ViewBuilder
        private var content: some View {
            if rows.isEmpty {
                EmptyGuide(title: emptyTitle) {
                    EmptyGuideTile(icon: emptyIcon)
                } detail: {
                    GuideBody(emptyHint)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                DSGroupedList {
                    Section {
                        ForEach(rows) { queueRow($0).listRowBackground(Color.backgroundSecondary) }
                    }
                }
                .listStyle(.insetGrouped)
                .contentMargins(.top, .space4, for: .scrollContent)
                .scrollContentBackground(.hidden)
                .background(Color.sheetBackground)
            }
        }

        private var panelEmptyState: some View {
            VStack(spacing: .space12) {
                EmptyGuideTile(icon: emptyIcon, tone: .accent)
                Text(emptyTitle)
                    .type(.headline4)
                Text(emptyHint)
                    .type(.body2(.regular), style: .secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, .space32)
            .padding(.horizontal, .space16)
            .frame(maxWidth: .infinity)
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
