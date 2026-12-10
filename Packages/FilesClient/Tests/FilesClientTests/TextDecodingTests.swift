@testable import FilesClient
import Foundation
import Testing
import TestUtils

struct TextDecodingTests {
    private func bytes(_ values: [UInt8]) -> Data {
        Data(values)
    }

    @Test(
        "a byte order mark picks its encoding, a UTF-32 mark included, and is stripped",
        arguments: [
            ([0xEF, 0xBB, 0xBF], String.Encoding.utf8),
            ([0xFF, 0xFE], .utf16LittleEndian),
            ([0xFE, 0xFF], .utf16BigEndian),
            ([0xFF, 0xFE, 0x00, 0x00], .utf32LittleEndian),
            ([0x00, 0x00, 0xFE, 0xFF], .utf32BigEndian),
        ] as [([UInt8], String.Encoding)]
    )
    func aMarkedFileDecodesInItsEncoding(mark: [UInt8], encoding: String.Encoding) throws {
        let body = try #require(Constants.accentedText.data(using: encoding))
        #expect(FilesService.decodeText(bytes(mark) + body) == Constants.accentedText)
    }

    @Test(
        "markless UTF-16 decodes in both byte orders instead of becoming NUL separated text",
        arguments: [Constants.greeting, Constants.chinese, Constants.russian],
        [String.Encoding.utf16LittleEndian, .utf16BigEndian]
    )
    func marklessUTF16Decodes(text: String, encoding: String.Encoding) throws {
        #expect(try FilesService.decodeText(#require(text.data(using: encoding))) == text)
    }

    @Test(arguments: ["naïve ✓ 日本語", "a\tb\r\nc\n"])
    func validUTF8IsReadAsItIsWithTabsAndLineBreaks(text: String) {
        #expect(FilesService.decodeText(Data(text.utf8)) == text)
    }

    @Test
    func invalidUTF8FallsBackToWindows1252WithItsExtraPunctuation() {
        // 0x80 is the euro sign and 0x93/0x94 are curly quotes in Windows 1252, controls in Latin-1.
        let data = bytes([0x80, 0x20, 0x93, 0x63, 0x61, 0x66, 0xE9, 0x94])
        #expect(FilesService.decodeText(data) == "€ “café”")
    }

    @Test
    func anEvenLengthLatin1FileIsNotDecodedAsUTF16Garbage() {
        let data = bytes([0x61, 0x62, 0xE9, 0xE9])
        #expect(FilesService.decodeText(data) == "abéé")
    }

    @Test
    func bytesUndefinedInWindows1252ThatLatin1TurnsIntoControlsAreRejectedAsNotText() {
        let data = bytes([0x61, 0x81, 0x62])
        #expect(FilesService.decodeText(data) == nil)
    }

    @Test
    func aMarkThenALoneSurrogateIsNotTextBecauseItsLegacyReadingHoldsANul() {
        #expect(FilesService.decodeText(bytes([0xFF, 0xFE, 0x00, 0xD8])) == nil)
    }

    @Test
    func utf8WithANulIsBinaryNotText() {
        #expect(FilesService.decodeText(Data("hello world, this is text\0\0 and more text after it".utf8)) == nil)
    }

    @Test
    func aPNGHeaderIsBinaryNotText() {
        #expect(FilesService.decodeText(bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) == nil)
    }

    @Test
    func emptyDataIsEmptyText() {
        #expect(FilesService.decodeText(Data()) == "")
    }

    @Test
    func aSingleByteIsNotTreatedAsUTF16() {
        #expect(FilesService.decodeText(bytes([0x41])) == "A")
    }

    @Test
    func aMarkFollowedByInvalidBytesFallsThroughToWindows1252() {
        let utf8Mark = bytes([0xEF, 0xBB, 0xBF, 0x63, 0x61, 0x66, 0xE9])
        #expect(FilesService.decodeText(utf8Mark) == "café")
    }

    @Test(arguments: [
        "Café au lait, crème brûlée et œufs",
        "Größe: 10 Straße, schön",
        "ab éé",
        "Señor Núñez said hello",
    ])
    func latin1TextWithAccentsIsNeverTakenForUTF16(text: String) throws {
        let data = try #require(text.data(using: .windowsCP1252))
        #expect(FilesService.decodeText(data) == text)
    }

    @Test
    func randomBinaryDataIsNeverTakenForUTF16() {
        var generator = SplitMix64(seed: 0x5EED)
        for _ in 0 ..< 200 {
            let length = Int(generator.next() % 64) * 2 + 8
            let data = Data((0 ..< length).map { _ in UInt8(truncatingIfNeeded: generator.next()) })
            guard String(data: data, encoding: .utf8) == nil, !data.contains(0) else { continue }
            let legacy = String(data: data, encoding: .windowsCP1252) ?? String(data: data, encoding: .isoLatin1)
            let decoded = FilesService.decodeText(data)
            #expect(decoded == nil || decoded == legacy)
        }
    }
}

private enum Constants {
    static let greeting = TestValue.helloWorld
    static let accentedText = "héllo"
    static let chinese = "你好世界，这是一个没有字节顺序标记的测试文件"
    static let russian = "Привет, мир! Это тестовый файл без метки порядка байтов."
}
