import SwiftUI

public extension Binding where Value: Sendable {
    static func forwarding(
        _ value: @autoclosure @escaping @MainActor () -> Value,
        to onChange: @escaping @MainActor (Value) -> Void
    ) -> Binding<Value> {
        Binding(
            get: { MainActor.assumeIsolated { value() } },
            set: { newValue in MainActor.assumeIsolated { onChange(newValue) } }
        )
    }
}
