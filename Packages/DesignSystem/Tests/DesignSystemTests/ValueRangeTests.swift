@testable import DesignSystem
import Testing

@Suite("Value range")
struct ValueRangeTests {
    private let range = ValueRange(bounds: 64 ... 2048, step: 8)

    @Test("A typed number counts at once when it is in range, and waits for the rest of it when it is not", arguments: [
        ("", nil as Int?),
        ("9", nil),
        ("10", 10),
        ("200", 200),
        ("201", nil),
    ])
    func typingInRange(typed: String, accepted: Int?) {
        #expect(ValueRange(bounds: 10 ... 200, step: 5).accepted(typed) == accepted)
    }

    @Test("values clamp into the bounds", arguments: [(0, 64), (64, 64), (500, 500), (9999, 2048)])
    func clamps(input: Int, expected: Int) {
        #expect(range.clamped(input) == expected)
    }

    @Test("a drag fraction snaps to the step and stays inside the bounds", arguments: [
        (-1.0, 64), (0.0, 64), (0.5, 1056), (1.0, 2048), (2.0, 2048), (0.001, 64),
    ])
    func snaps(fraction: Double, expected: Int) {
        #expect(range.snapped(fraction: fraction) == expected)
    }

    @Test("typed text commits inside the bounds and an empty field keeps the value", arguments: [
        ("9999", 2048), ("5", 64), ("500", 500), ("", 100),
    ])
    func commits(typed: String, expected: Int) {
        #expect(range.committed(typed, from: 100) == expected)
    }

    @Test("fraction is proportional and stays inside zero to one", arguments: [(0, 0.0), (64, 0), (2048, 1), (5000, 1)])
    func fractions(value: Int, expected: Double) {
        #expect(range.fraction(of: value) == expected)
    }

    @Test("fraction is zero for an empty span")
    func emptySpanFraction() {
        #expect(ValueRange(bounds: 5 ... 5, step: 1).fraction(of: 5) == 0)
    }

    private struct StepCase: Sendable, CustomTestStringConvertible {
        let value: Int
        let direction: Int
        let expected: Int

        var testDescription: String {
            "\(value) by \(direction)"
        }
    }

    @Test("stepping stops at the bounds", arguments: [
        StepCase(value: 70, direction: -1, expected: 64),
        StepCase(value: 2045, direction: 1, expected: 2048),
        StepCase(value: 100, direction: 1, expected: 108),
    ])
    private func stepping(testCase: StepCase) {
        #expect(range.stepped(from: testCase.value, direction: testCase.direction) == testCase.expected)
    }

    @Test("typed text keeps ASCII digits only, at most six", arguments: [
        ("12a3", "123"), ("", ""), ("1234567", "123456"), ("٣٤", ""), ("-5", "5"),
    ])
    func digits(typed: String, expected: String) {
        #expect(ValueRange.typedDigits(typed) == expected)
    }

    @Test("slider positions round to the nearest whole value", arguments: [(2.5, 3), (2.4, 2)])
    func sliderRounding(position: Double, expected: Int) {
        #expect(ValueRange.sliderValue(position) == expected)
    }
}
