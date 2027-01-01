@testable import DesignSystem
import NXTSwiftUI
import SwiftUI
import Testing

@MainActor
struct BindingPresentingTests {
    enum Prompt: Hashable, Sendable {
        case sort
        case peek
    }

    @Test("A presenting binding opens its own case and closes only its own case", arguments: [
        (Prompt?.none, true, Prompt?.some(.sort)),
        (nil, false, nil),
        (.sort, true, .sort),
        (.sort, false, nil),
        (.peek, true, .sort),
        (.peek, false, .peek),
    ])
    func presenting(current: Prompt?, value: Bool, expected: Prompt?) {
        var stored = current
        let binding = Binding(get: { stored }, set: { stored = $0 })
        let sort = binding.isPresenting(.sort)

        #expect(sort.wrappedValue == (current == .sort))
        sort.wrappedValue = value
        #expect(stored == expected)
    }
}
