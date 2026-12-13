import SwiftUI
import SwiftUIUtils
import Testing

struct ColorHexTests {
    @Test(arguments: ["#009cff", "009CFF", "  #009cff  ", "#009CFF\n"])
    func hexStringParsesWithAndWithoutHash(input: String) {
        #expect(Color(hexString: input) == Color(hex: 0x009CFF))
    }

    @Test(arguments: ["", "#", "#fff", "0009cff0", "not-a-color", "#gggggg", "##009cff"])
    func hexStringRejectsMalformedValues(input: String) {
        #expect(Color(hexString: input) == nil)
    }
}
