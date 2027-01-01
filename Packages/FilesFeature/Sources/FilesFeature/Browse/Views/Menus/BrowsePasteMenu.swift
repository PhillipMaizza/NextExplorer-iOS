import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// The Paste Here and Clear Clipboard pair for the empty space of a folder and the Mac table menu.
/// Present only while something is staged, so an empty menu never opens.
struct BrowsePasteMenu: View {
    let canPaste: Bool
    let onPaste: () -> Void
    let onClear: () -> Void

    var body: some View {
        Button(action: onPaste) {
            Label { Text(L10n.Browse.actionPasteHere) } icon: { IconKit.paste }
        }
        .disabled(!canPaste)
        #if os(macOS)
            .regularMenuShortcut(BrowseShortcut.paste)
        #endif
        Button(action: onClear) {
            Label { Text(L10n.Browse.actionClearClipboard) } icon: { IconKit.close }
        }
    }
}

#Preview("Paste menu") {
    Menu(L10n.Browse.actionPasteHere) {
        BrowsePasteMenu(canPaste: true, onPaste: {}, onClear: {})
    }
}

/// Invisible long press target filling the space past the last row: a plain `.contextMenu` on
/// the whole list or scroll container lifts a snapshot of the entire list on long press, which
/// reads as the list jumping. Scoping it to this transparent trailing area keeps the list still.
struct BrowsePasteTarget: View {
    let store: StoreOf<BrowseFeature>
    let shouldKeepClipboard: Bool
    var isListRow = false

    var body: some View {
        if store.isClipboardMenuShown {
            if isListRow {
                target
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                target
            }
        }
    }

    private var target: some View {
        Color.clear
            .frame(maxWidth: .infinity, minHeight: Constants.minHeight)
            .contentShape(Rectangle())
            .contextMenu {
                BrowsePasteMenu(
                    canPaste: store.canPasteHere,
                    onPaste: {
                        store.send(
                            .pasteButtonTapped(keepItemsAfterCopy: shouldKeepClipboard),
                            animation: DSMotion.listDiff
                        )
                    },
                    onClear: { store.send(.clipboardCleared, animation: DSMotion.listDiff) }
                )
            }
    }

    private enum Constants {
        static let minHeight: CGFloat = 260
    }
}
