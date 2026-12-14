import SwiftUI

public extension Toggle {
    init(isOn: Bool, onToggle: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.init(isOn: Binding(get: { isOn }, set: { _ in onToggle() }), label: label)
    }
}
