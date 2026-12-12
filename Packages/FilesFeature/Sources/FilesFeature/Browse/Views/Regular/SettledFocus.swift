import SwiftUI

/// Takes focus when an inline editor appears and keeps it through the focus bounce that follows a
/// context menu or the Return that started the edit: a loss within the first 0.6 s takes focus
/// back instead of ending the edit.
private struct SettledFocus: ViewModifier {
    static let settleInterval: TimeInterval = 0.6

    var isFocused: FocusState<Bool>.Binding
    let isEditing: () -> Bool
    let onGain: () -> Void
    let onLoss: () -> Void
    @State private var appearedAt = Date.distantPast

    func body(content: Content) -> some View {
        content
            .focused(isFocused)
            .onAppear {
                appearedAt = .now
                isFocused.wrappedValue = true
                // The table takes focus back once it finishes handling the key; asking again on
                // the next turn of the run loop lands after that.
                DispatchQueue.main.async { isFocused.wrappedValue = true }
            }
            .onChange(of: isFocused.wrappedValue) { _, focused in
                guard !focused else { return onGain() }
                guard isEditing() else { return }
                if Date.now.timeIntervalSince(appearedAt) < Self.settleInterval {
                    isFocused.wrappedValue = true
                } else {
                    onLoss()
                }
            }
    }
}

extension View {
    func settledFocus(
        _ isFocused: FocusState<Bool>.Binding,
        isEditing: @escaping () -> Bool = { true },
        onGain: @escaping () -> Void = {},
        onLoss: @escaping () -> Void
    ) -> some View {
        modifier(SettledFocus(isFocused: isFocused, isEditing: isEditing, onGain: onGain, onLoss: onLoss))
    }
}
