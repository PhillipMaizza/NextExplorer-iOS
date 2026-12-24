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
            DSNoticeCard(
                .staged(
                    staged.title,
                    detail: staged.detail,
                    icon: staged.operation == .move ? IconKit.cut : IconKit.copy,
                    actionTitle: L10n.Browse.actionPasteHere,
                    action: staged.refusal == nil ? onPaste : nil
                ),
                closeLabel: L10n.Browse.actionClearClipboard,
                onAction: onPaste,
                onClose: onClear
            )
            .environment(\.colorScheme, .dark)
            .padding(.horizontal, .space16)
            .padding(.bottom, .space8)
            .liftsToasts()
        }
    }

    private extension StagedClipboard {
        var detail: String {
            switch refusal {
            case .noFolder: L10n.Browse.pasteOpenFolder
            case .noRights: L10n.Browse.destinationPickerNoRights
            case .intoItself: L10n.Browse.destinationPickerIntoItself
            case .alreadyThere: L10n.Browse.pasteAlreadyHere
            case nil: operation == .move ? L10n.Browse.readyToMove : L10n.Browse.readyToPaste
            }
        }
    }

    #Preview {
        TabView {
            Color.backgroundPrimary
                .safeAreaInset(edge: .bottom) {
                    BrowsePasteBar(
                        staged: StagedClipboard(title: SampleName.notesText, operation: .copy, refusal: nil),
                        onPaste: {},
                        onClear: {}
                    )
                }
                .tabItem { IconKit.folder }
        }
    }

    #Preview("Can't paste") {
        BrowsePasteBar(
            staged: StagedClipboard(title: SampleName.notesText, operation: .move, refusal: .alreadyThere),
            onPaste: {},
            onClear: {}
        )
    }
#endif
