import SwiftUI

public extension View {
    func tableContextMenu<ID: Hashable>(
        selection: Set<ID>,
        @ViewBuilder menu: @escaping (Set<ID>) -> some View,
        primaryAction: @escaping (Set<ID>) -> Void
    ) -> some View {
        contextMenu(forSelectionType: ID.self) { menu($0).labelStyle(.titleAndIcon) } primaryAction: {
            primaryAction($0)
        }
        #if os(macOS)
        .macTableContextPanel(selection: selection, menu: menu)
        #endif
    }

    #if os(iOS)
        func rowTag(_: some Hashable) -> some View {
            self
        }
    #endif
}
