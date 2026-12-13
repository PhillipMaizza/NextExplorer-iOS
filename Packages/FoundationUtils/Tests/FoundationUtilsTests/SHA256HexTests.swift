import FoundationUtils
import Testing

struct SHA256HexTests {
    @Test(arguments: [
        ("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
        ("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
    ])
    func hashesUTF8BytesToLowercaseHex(input: String, expected: String) {
        #expect(input.sha256Hex() == expected)
    }

    @Test(arguments: [0, 1, 8, 32])
    func byteCountKeepsTheDigestPrefix(byteCount: Int) {
        let full = "abc".sha256Hex()
        #expect("abc".sha256Hex(byteCount: byteCount) == String(full.prefix(byteCount * 2)))
    }

    @Test
    func padsEachByteToTwoDigits() {
        #expect([0x00, 0x0A, 0xFF].hexString == "000aff")
    }
}
