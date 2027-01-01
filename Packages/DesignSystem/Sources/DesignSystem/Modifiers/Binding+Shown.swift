import SwiftUI

public extension Binding where Value == Bool {
    static func shown(
        _ isShown: @autoclosure @escaping () -> Bool,
        onDismiss: @escaping () -> Void = {}
    ) -> Binding<Bool> {
        Binding(
            get: isShown,
            set: { isPresented in
                if !isPresented {
                    onDismiss()
                }
            }
        )
    }
}
