public extension Character {
    /// A digit `Int` can read. `isNumber` also takes fractions and digits of other scripts.
    var isASCIIDigit: Bool {
        isASCII && isNumber
    }
}
