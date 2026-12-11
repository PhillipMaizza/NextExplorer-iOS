import DesignSystem
import Localization
import SwiftUI

struct BrowseClipboardMenu: View {
    let pasteTitle: String
    let canPaste: Bool
    let onPaste: () -> Void
    let onClear: () -> Void

    var body: some View {
        Section {
            Button(action: onPaste) {
                Label { Text(pasteTitle) } icon: { IconKit.paste }
            }
            .disabled(!canPaste)
            Button(action: onClear) {
                Label { Text(L10n.Browse.actionClearClipboard) } icon: { IconKit.close }
            }
        }
    }
}

#Preview {
    Menu(L10n.Browse.actionClearClipboard) {
        BrowseClipboardMenu(pasteTitle: L10n.Browse.actionPaste, canPaste: true, onPaste: {}, onClear: {})
    }
}
