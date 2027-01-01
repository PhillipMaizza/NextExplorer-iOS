import SwiftUI

@MainActor
public extension Toggle {
    init(isOn: Bool, onToggle: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {
        self.init(isOn: Binding(get: { isOn }, set: { _ in onToggle() }), label: label)
    }
}
