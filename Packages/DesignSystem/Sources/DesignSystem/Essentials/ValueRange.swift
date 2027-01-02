import Foundation

struct ValueRange {
    static let maxTypedDigits = 6

    let bounds: ClosedRange<Int>
    let step: Int

    func clamped(_ value: Int) -> Int {
        min(max(value, bounds.lowerBound), bounds.upperBound)
    }

    func committed(_ typed: String, from value: Int) -> Int {
        Int(typed).map(clamped) ?? value
    }

    func accepted(_ typed: String) -> Int? {
        Int(typed).flatMap { bounds.contains($0) ? $0 : nil }
    }

    func fraction(of value: Int) -> Double {
        let span = bounds.upperBound - bounds.lowerBound
        guard span > 0 else { return 0 }
        return Double(clamped(value) - bounds.lowerBound) / Double(span)
    }

    func snapped(fraction: Double) -> Int {
        let clampedFraction = min(max(fraction, 0), 1)
        let raw = Double(bounds.lowerBound) + Double(bounds.upperBound - bounds.lowerBound) * clampedFraction
        return clamped(Int((raw / Double(step)).rounded()) * step)
    }

    func stepped(from value: Int, direction: Int) -> Int {
        direction < 0 ? max(value - step, bounds.lowerBound) : min(value + step, bounds.upperBound)
    }

    static func typedDigits(_ typed: String) -> String {
        String(typed.filter { $0.isASCII && $0.isWholeNumber }.prefix(maxTypedDigits))
    }

    static func sliderValue(_ position: Double) -> Int {
        Int(position.rounded())
    }
}
