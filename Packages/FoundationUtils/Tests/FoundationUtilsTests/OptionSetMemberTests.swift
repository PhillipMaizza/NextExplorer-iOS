import FoundationUtils
import Testing

struct OptionSetMemberTests {
    struct Flags: OptionSet {
        let rawValue: Int
        static let one = Flags(rawValue: 1)
        static let two = Flags(rawValue: 2)
    }

    @Test(arguments: [
        (start: Flags([]), member: Flags.one, isOn: true, expected: Flags.one),
        (Flags.one, Flags.one, true, Flags.one),
        (Flags.one, Flags.two, true, Flags([.one, .two])),
        (Flags([.one, .two]), Flags.one, false, Flags.two),
        (Flags.two, Flags.one, false, Flags.two),
        (Flags([]), Flags.one, false, Flags([])),
    ])
    func setAddsOrRemovesOnlyThatMember(start: Flags, member: Flags, isOn: Bool, expected: Flags) {
        var flags = start
        flags.set(member, to: isOn)
        #expect(flags == expected)
    }
}
