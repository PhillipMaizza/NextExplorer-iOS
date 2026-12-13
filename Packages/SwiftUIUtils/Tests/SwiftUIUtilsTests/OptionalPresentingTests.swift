import SwiftUI
import SwiftUIUtils
import Testing

struct OptionalPresentingTests {
    @Test(arguments: [
        (start: nil as Int?, value: 1, isOn: true, expected: 1 as Int?),
        (1, 1, true, 1),
        (2, 1, true, 1),
        (1, 1, false, nil),
        (2, 1, false, 2),
        (nil, 1, false, nil),
    ])
    func presentingSetsOrClearsOnlyThatCase(start: Int?, value: Int, isOn: Bool, expected: Int?) {
        var selection = start
        selection[presenting: value] = isOn
        #expect(selection == expected)
    }

    @Test(arguments: [(nil as Int?, false), (1, true), (2, false)])
    func presentingReadsWhetherTheCaseIsSelected(selection: Int?, expected: Bool) {
        #expect(selection[presenting: 1] == expected)
    }
}
