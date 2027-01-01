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

    struct TransferQueueRowView: View {
        let row: TransferQueueRow
        let queue: TransferQueue
        let onCancel: () -> Void
        let onRetry: () -> Void
        let onRemedy: (TransferRemedy) -> Void
        @Environment(\.isRegularLayout) private var isRegularLayout

        var body: some View {
            HStack(spacing: Constants.rowSpacing) {
                picture
                VStack(alignment: .leading, spacing: Constants.textSpacing) {
                    Text(row.name)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(isRegularLayout ? 2 : 3)
                        .truncationMode(.middle)
                    subtitle
                }
                Spacer(minLength: Constants.rowSpacing)
                control
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(row.name)
            .accessibilityValue(row.spokenStatus)
            .accessibilityActions { spokenActions }
        }

        @ViewBuilder
        private var picture: some View {
            if let file = row.file {
                PickedFilePicture(file: file, size: Constants.rowIconSize) { FileTypeIcon(kind: $0) }
            } else {
                FileTypeIcon(kind: (row.name as NSString).pathExtension)
                    .frame(width: Constants.rowIconSize, height: Constants.rowIconSize)
            }
        }

        @ViewBuilder
        private var spokenActions: some View {
            if case let .blocked(_, remedy) = row.status, let title = remedy.buttonTitle {
                Button(title) { onRemedy(remedy) }
            }
            ForEach(row.status.phoneActions, id: \.self) { action in
                Button(action.label) {
                    switch action {
                    case .cancel, .clear: onCancel()
                    case .retry: onRetry()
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
        private var subtitle: some View {
            switch row.status {
            case .waiting, .done, .failed, .blocked, .rejected:
                if let text = row.shownCaption(in: queue) {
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
        private var control: some View {
            if row.note == nil, case let .blocked(_, remedy) = row.status, let title = remedy.buttonTitle {
                HStack(spacing: .space12) {
                    Button(title) { onRemedy(remedy) }
                        .buttonStyle(.ds(.secondary, size: .small))
                        .fixedSize()
                    removeButton(.clear)
                }
            } else if row.status.phoneActions.isEmpty {
                IconKit.checkmarkCircleFill
                    .iconFrame(Constants.controlSize)
                    .foregroundStyle(Color.positive)
            } else {
                HStack(spacing: .space12) {
                    ForEach(row.status.phoneActions, id: \.self) { queueControl($0) }
                }
            }
        }

        @ViewBuilder
        private func queueControl(_ action: TransferRowAction) -> some View {
            switch action {
            case .cancel, .clear:
                removeButton(action)
            case .retry:
                Button { onRetry() } label: {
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

        private func removeButton(_ action: TransferRowAction) -> some View {
            DSCloseButton(size: .small, accessibilityLabel: action.label) { onCancel() }
        }
    }

    #Preview {
        TransferQueueRowView(
            row: TransferQueueRow(id: UUID(), name: SampleName.notesText, status: .waiting),
            queue: .uploads,
            onCancel: {},
            onRetry: {},
            onRemedy: { _ in }
        )
        .padding()
    }
#endif
