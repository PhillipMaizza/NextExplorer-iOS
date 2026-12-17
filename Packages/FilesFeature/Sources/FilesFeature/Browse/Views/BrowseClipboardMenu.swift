import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct BrowseClipboardMenu: View {
    let pasteTitle: String
    let canPaste: Bool
    let onPaste: () -> Void
    let onClear: () -> Void

    var body: some View {
        Section {
            MenuAction(pasteTitle, IconKit.paste, action: onPaste)
                .disabled(!canPaste)
            MenuAction(L10n.Browse.actionClearClipboard, IconKit.close, action: onClear)
        }
    }
}

#Preview {
    Menu(L10n.Browse.actionClearClipboard) {
        BrowseClipboardMenu(pasteTitle: L10n.Browse.actionPaste, canPaste: true, onPaste: {}, onClear: {})
    }
}
