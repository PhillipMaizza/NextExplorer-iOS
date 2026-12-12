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
