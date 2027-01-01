import SwiftUI

public extension Binding where Value == Bool {
    static func shown(
        _ isShown: @autoclosure @escaping @MainActor () -> Bool,
        onDismiss: @escaping @MainActor () -> Void = {}
    ) -> Binding<Bool> {
        Binding(
            get: { MainActor.assumeIsolated { isShown() } },
            set: { isPresented in
                if !isPresented {
                    MainActor.assumeIsolated { onDismiss() }
                }
            }
        )
    }
}

@MainActor
public extension Binding {
    static func presented<Item>(
        _ item: Item?,
        onDismiss: @escaping @MainActor () -> Void
    ) -> Binding<Item?> where Value == Item? {
        Binding(
            get: { item },
            set: { newItem in
                if newItem == nil {
                    MainActor.assumeIsolated { onDismiss() }
                }
            }
        )
    }
}
