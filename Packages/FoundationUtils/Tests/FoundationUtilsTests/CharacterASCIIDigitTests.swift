import FoundationUtils
import Testing

struct CharacterASCIIDigitTests {
    @Test(arguments: [
        ("0" as Character, true),
        ("9", true),
        ("a", false),
        ("٣", false),
        ("½", false),
        (" ", false),
    ])
    func acceptsOnlyASCIIDigits(character: Character, expected: Bool) {
        #expect(character.isASCIIDigit == expected)
    }
}
