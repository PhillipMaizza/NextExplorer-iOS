@testable import DesignSystem
import Testing

@Suite("Value range")
struct ValueRangeTests {
    private let range = ValueRange(bounds: 64 ... 2048, step: 8)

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

    @Test("fraction is zero for an empty span and proportional otherwise")
    func fractions() {
        #expect(ValueRange(bounds: 5 ... 5, step: 1).fraction(of: 5) == 0)
        #expect(range.fraction(of: 64) == 0)
        #expect(range.fraction(of: 2048) == 1)
        #expect(range.fraction(of: 5000) == 1)
    }

    @Test("stepping stops at the bounds")
    func stepping() {
        #expect(range.stepped(from: 70, direction: -1) == 64)
        #expect(range.stepped(from: 2045, direction: 1) == 2048)
        #expect(range.stepped(from: 100, direction: 1) == 108)
    }

    @Test("typed text keeps ASCII digits only, at most six", arguments: [
        ("12a3", "123"), ("", ""), ("1234567", "123456"), ("٣٤", ""), ("-5", "5"),
    ])
    func digits(typed: String, expected: String) {
        #expect(ValueRange.typedDigits(typed) == expected)
    }

    @Test("slider positions round to the nearest whole value")
    func sliderRounding() {
        #expect(ValueRange.sliderValue(2.5) == 3)
        #expect(ValueRange.sliderValue(2.4) == 2)
    }
}
