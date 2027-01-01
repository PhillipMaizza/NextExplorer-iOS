import ComposableArchitecture
import DesignSystem
import SwiftUI

public extension View {
    func tipJarSheet(_ store: Binding<StoreOf<TipJarFeature>?>, onClose: @escaping () -> Void) -> some View {
        modifier(TipJarSheetHost(store: store, onClose: onClose))
    }
}

private struct TipJarSheetHost: ViewModifier {
    let store: Binding<StoreOf<TipJarFeature>?>
    let onClose: () -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        if isRegularLayout {
            content.sheet(item: store) { TipJarDialog(store: $0, onClose: onClose) }
        } else {
            content.dsSheet(item: store) { TipJarSheet(store: $0, onClose: onClose) }
        }
    }
}
