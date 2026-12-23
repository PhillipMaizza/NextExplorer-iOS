import SwiftUI

public extension View {
    func fieldStep<Field: Hashable>(
        _ field: Field,
        in focus: FocusState<Field?>.Binding,
        next: Field
    ) -> some View {
        focused(focus, equals: field)
            .submitLabel(.next)
            .onSubmit { focus.wrappedValue = next }
    }

    func lastFieldStep<Field: Hashable>(
        _ field: Field,
        in focus: FocusState<Field?>.Binding,
        onGo: @escaping () -> Void
    ) -> some View {
        focused(focus, equals: field)
            .submitLabel(.go)
            .onSubmit(onGo)
    }
}
