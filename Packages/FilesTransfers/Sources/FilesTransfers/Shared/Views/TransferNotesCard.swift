import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let shape = RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
    static let openTurn = Angle.degrees(90)
}

struct TransferNotesCard: View {
    let title: String
    let notes: [TransferQueueNote]
    let onRemedy: (TransferRemedy) -> Void
    @State private var disclosure = DisclosureState.collapsed
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            Button {
                withAnimation(DSMotion.disclosure) { disclosure.toggle() }
            } label: {
                HStack(spacing: .space8) {
                    IconKit.errorFill
                        .iconFrame(.size16)
                        .foregroundStyle(Color.negativeText)
                        .accessibilityHidden(true)
                    Text(title).type(.body3(.semibold), style: .primaryOnSurface)
                    Spacer(minLength: .space8)
                    IconKit.chevronRight
                        .iconFrame(.size12)
                        .foregroundStyle(Color.secondaryDS)
                        .rotationEffect(disclosure.isExpanded ? Metrics.openTurn : .zero)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, .space12)
                .padding(.vertical, .space8)
                .frame(minHeight: .size48)
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityAddTraits(disclosure.isExpanded ? .isSelected : [])
            if disclosure.isExpanded {
                ForEach(notes, id: \.self) { note in
                    Divider()
                    reason(note)
                }
            }
        }
        .background(Metrics.shape.fill(Color.negative.opacity(.opacityTint)))
        .clipShape(Metrics.shape)
        .announcesError(title)
    }

    private func reason(_ note: TransferQueueNote) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .space12))
            : AnyLayout(HStackLayout(spacing: .space12))
        return layout {
            Text(note.message)
                .type(.body3(.regular), style: .primaryOnSurface)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let title = note.remedy.buttonTitle {
                Button { onRemedy(note.remedy) } label: {
                    Text(title).type(.body3(.semibold), style: .link)
                }
                .buttonStyle(DSPressableButtonStyle())
                .dsMinimumHitTarget()
                .fixedSize()
            }
        }
        .padding(.space12)
    }
}

#Preview {
    TransferNotesCard(
        title: L10n.Transfers.uploadProblems(2),
        notes: [
            TransferQueueNote(message: L10n.Error.clientCertificateRequired, remedy: .addCertificate),
            TransferQueueNote(message: L10n.Error.serverCertificateNotTrusted, remedy: .fixCertificate),
        ],
        onRemedy: { _ in }
    )
    .padding(.space16)
}
