@testable import DesignSystem
import NXTSwiftUI
import SwiftUI
import Testing

@MainActor
struct BindingForwardingTests {
    @Test("A forwarding binding reads the value as it is now and sends every write to the closure")
    func forwardingReadsLiveAndSendsWrites() {
        var current = "a"
        var received: [String] = []
        let binding = Binding<String>.forwarding(current, to: { received.append($0) })

        #expect(binding.wrappedValue == "a")
        current = "b"
        #expect(binding.wrappedValue == "b")

        binding.wrappedValue = "x"
        binding.wrappedValue = "y"
        #expect(received == ["x", "y"])
    }
}
