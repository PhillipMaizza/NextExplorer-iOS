#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct BrowsePasteBar: View {
        let staged: StagedClipboard
        let onPaste: () -> Void
        let onClear: () -> Void

        var body: some View {
            HStack(spacing: .space12) {
                VStack(alignment: .leading, spacing: .space2) {
                    Text(staged.title)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(staged.isMove ? L10n.Browse.readyToMove : L10n.Browse.readyToPaste)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: .space8)
                Button(L10n.Browse.actionPasteHere, action: onPaste)
                    .buttonStyle(.ds(.primary))
                    .disabled(!staged.canPaste)
                DSCloseButton(size: .small, accessibilityLabel: L10n.Browse.actionClearClipboard, action: onClear)
            }
            .padding(.leading, .space16)
            .padding(.trailing, .space12)
            .padding(.vertical, .space4)
            .background {
                RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
                    .fill(Color.backgroundSecondary)
                    .elevation(.level4)
            }
            .padding(.horizontal, .space16)
            .padding(.bottom, .space8)
        }
    }

    #Preview {
        VStack {
            BrowsePasteBar(
                staged: StagedClipboard(title: SampleName.notesText, isMove: false, canPaste: true),
                onPaste: {},
                onClear: {}
            )
            BrowsePasteBar(
                staged: StagedClipboard(title: SampleName.notesText, isMove: true, canPaste: false),
                onPaste: {},
                onClear: {}
            )
        }
        .padding(.vertical)
        .background(Color.backgroundPrimary)
    }
#endif
