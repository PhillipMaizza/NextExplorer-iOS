public extension OptionSet {
    mutating func set(_ member: Self, to isOn: Bool) {
        if isOn {
            formUnion(member)
        } else {
            subtract(member)
        }
    }
}
