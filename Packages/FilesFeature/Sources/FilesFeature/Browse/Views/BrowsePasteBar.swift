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
                    icon: staged.operation.pasteIcon,
                    actionTitle: L10n.Browse.actionPasteHere,
                    action: staged.refusal == nil ? onPaste : nil
                ),
                closeLabel: L10n.Browse.actionClearClipboard,
                onAction: onPaste,
                onClose: onClear
            )
            .padding(.horizontal, .space16)
            .padding(.bottom, .space16)
            .liftsToasts()
        }
    }

    private extension TransferOperation {
        var pasteIcon: Image {
            switch self {
            case .move: IconKit.cut
            case .copy: IconKit.copy
            }
        }

        var readyText: String {
            switch self {
            case .move: L10n.Browse.readyToMove
            case .copy: L10n.Browse.readyToPaste
            }
        }
    }

    private extension StagedClipboard {
        var detail: String {
            switch refusal {
            case .noFolder: L10n.Browse.pasteOpenFolder
            case .noRights: L10n.Browse.destinationPickerNoRights
            case .intoItself: L10n.Browse.destinationPickerIntoItself
            case .alreadyThere: L10n.Browse.pasteAlreadyHere
            case nil: operation.readyText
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
