import CoreModels
import Foundation

extension FilesService {
    /// Stands in for the version of a file opened from its pinned copy; never a real server ETag.
    static let offlineCopyETag = #""offline-copy""#

    /// The pinned copy as editor text, refused above the backend editor cap (so the offline editor
    /// never opens what the server would not) and when the bytes are not plain text.
    static func offlineEditorText(at url: URL) -> String? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = (attributes[.size] as? NSNumber)?.intValue,
              size <= EditorLimits.maxFileSizeBytes,
              let bytes = try? Data(contentsOf: url)
        else { return nil }
        return decodeText(bytes)
    }

    enum EditorLimits {
        /// `MAX_EDITOR_FILE_SIZE` in `backend/src/services/textEditorService.js` (its default, which
        /// `config.editor.maxFileSizeBytes` can raise).
        static let maxFileSizeBytes = 1 * bytesPerKibibyte * bytesPerKibibyte
        static let bytesPerKibibyte = 1024
    }

    /// Decodes a pinned text file's bytes, or nil when they are not plain text (a NUL or another
    /// control character in the decoded result is the tell of binary data).
    static func decodeText(_ data: Data) -> String? {
        guard let text = decodeCandidate(data), !text.unicodeScalars.contains(where: TextDecoding.isBinaryTell) else {
            return nil
        }
        return text
    }

    /// A byte order mark decides first, then markless UTF 16 (only when its zero byte pattern gives it
    /// away, since any even length data decodes as UTF 16, and it must precede UTF 8 because zero bytes
    /// are valid UTF 8), then strict UTF 8, then Windows 1252, and Latin 1 last because it accepts
    /// every byte.
    private static func decodeCandidate(_ data: Data) -> String? {
        for mark in ByteOrderMark.all where data.starts(with: mark.bytes) {
            let body = data.dropFirst(mark.bytes.count)
            if let text = String(data: body, encoding: mark.encoding) {
                return text
            }
            // A mark in front of bytes that do not decode as that encoding was a coincidence of a
            // legacy encoded file, so the legacy decoding gets the bytes instead of nil.
            return legacyDecode(mark.encoding == .utf8 ? Data(body) : data)
        }
        if let encoding = marklessUTF16Encoding(of: data), let text = String(data: data, encoding: encoding) {
            return text
        }
        let utf8Text = String(data: data, encoding: .utf8)
        // Cyrillic, Greek or Hebrew UTF 16 is also valid UTF 8, made of control characters, so UTF 8
        // only wins when it reads like text.
        if let utf8Text, !utf8Text.unicodeScalars.contains(where: TextDecoding.isUnexpectedControl) {
            return utf8Text
        }
        if let text = nonLatinUTF16Text(of: data) {
            return text
        }
        return utf8Text ?? legacyDecode(data)
    }

    private static func legacyDecode(_ data: Data) -> String? {
        String(data: data, encoding: .windowsCP1252) ?? String(data: data, encoding: .isoLatin1)
    }

    /// Markless UTF 16 of CJK, Cyrillic or other non Latin text has no zero bytes to give it away.
    /// Accepted only when one byte order decodes cleanly, almost every code unit is a character of a
    /// known script (or plain ASCII), and the text is not the byte pair pattern of ASCII shaped
    /// legacy text read two bytes at a time, which also lands in the CJK block.
    private static func nonLatinUTF16Text(of data: Data) -> String? {
        guard data.count >= TextDecoding.minimumUTF16Bytes,
              data.count.isMultiple(of: TextDecoding.utf16UnitBytes)
        else {
            return nil
        }
        let candidates = [String.Encoding.utf16LittleEndian, .utf16BigEndian].compactMap { encoding -> String? in
            guard let text = String(data: data, encoding: encoding), isPlausibleUTF16Text(text),
                  !isASCIIPairPattern(data, encoding: encoding)
            else { return nil }
            return text
        }
        return candidates.count == 1 ? candidates.first : nil
    }

    private static func isPlausibleUTF16Text(_ text: String) -> Bool {
        var plausibleCount = 0
        var totalCount = 0
        for scalar in text.unicodeScalars {
            totalCount += 1
            if scalar == TextDecoding.replacementScalar {
                return false
            }
            if TextDecoding.plausibleScalarRanges.contains(where: { $0.contains(scalar.value) }) {
                plausibleCount += 1
            }
        }
        guard totalCount > 0 else { return false }
        return Double(plausibleCount) / Double(totalCount) >= TextDecoding.minimumPlausibleShare
    }

    private static func isASCIIPairPattern(_ data: Data, encoding _: String.Encoding) -> Bool {
        let bytes = Array(data.prefix(TextDecoding.sampleBytes))
        let pairs = stride(from: 0, to: bytes.count - 1, by: TextDecoding.utf16UnitBytes).map { (
            bytes[$0],
            bytes[$0 + 1]
        ) }
        guard !pairs.isEmpty else { return false }
        let asciiPairs = pairs.filter {
            TextDecoding.printableASCIIBytes.contains($0.0) && TextDecoding.printableASCIIBytes.contains($0.1)
        }
        return Double(asciiPairs.count) / Double(pairs.count) > TextDecoding.maximumASCIIPairShare
    }

    private struct ByteOrderMark {
        let bytes: [UInt8]
        let encoding: String.Encoding

        /// UTF 32 little endian first: its mark begins with the whole UTF 16 little endian mark.
        static let all = [
            ByteOrderMark(bytes: [0xFF, 0xFE, 0x00, 0x00], encoding: .utf32LittleEndian),
            ByteOrderMark(bytes: [0x00, 0x00, 0xFE, 0xFF], encoding: .utf32BigEndian),
            ByteOrderMark(bytes: [0xEF, 0xBB, 0xBF], encoding: .utf8),
            ByteOrderMark(bytes: [0xFF, 0xFE], encoding: .utf16LittleEndian),
            ByteOrderMark(bytes: [0xFE, 0xFF], encoding: .utf16BigEndian),
        ]
    }

    /// Text in UTF 16 without a mark has a zero byte beside most characters, always at the same
    /// parity. Real Latin 1 or Windows 1252 text has no zero bytes at all.
    private static func marklessUTF16Encoding(of data: Data) -> String.Encoding? {
        let evenCount = min(data.count, TextDecoding.sampleBytes) / 2 * 2
        guard evenCount >= 2 else { return nil }
        let sample = Array(data.prefix(evenCount))
        var zerosAtEven = 0
        var zerosAtOdd = 0
        for (index, byte) in sample.enumerated() where byte == 0 {
            if index.isMultiple(of: 2) {
                zerosAtEven += 1
            } else {
                zerosAtOdd += 1
            }
        }
        let threshold = sample.count / TextDecoding.minimumZeroShareDivisor
        if zerosAtOdd >= threshold, zerosAtEven == 0, zerosAtOdd > 0 {
            return .utf16LittleEndian
        }
        if zerosAtEven >= threshold, zerosAtOdd == 0, zerosAtEven > 0 {
            return .utf16BigEndian
        }
        return nil
    }

    private enum TextDecoding {
        static let sampleBytes = 512
        /// A zero byte beside at least a quarter of the sampled bytes marks UTF 16 text.
        static let minimumZeroShareDivisor = 4
        static let utf16UnitBytes = 2
        /// Sixteen code units: shorter data is too little evidence to call it UTF 16, since random bytes
        /// pass the per unit checks often enough at four.
        static let minimumUTF16Bytes = 32
        static let minimumPlausibleShare = 0.95
        /// Half of real CJK units have both bytes in the printable ASCII range; ASCII shaped legacy
        /// text read as UTF 16 has nearly all of them there.
        static let maximumASCIIPairShare = 0.6
        static let printableASCIIBytes: ClosedRange<UInt8> = 0x20 ... 0x7E

        static let replacementScalar = Unicode.Scalar(0xFFFD) ?? " "
        static let firstPrintableScalar: UInt32 = 0x20
        static let textControlScalars: Set<Unicode.Scalar> = ["\t", "\n", "\r"]

        static func isUnexpectedControl(_ scalar: Unicode.Scalar) -> Bool {
            scalar.value < firstPrintableScalar && !textControlScalars.contains(scalar)
        }

        /// C0 controls other than tab, line feed and carriage return, plus DEL and the C1 controls
        /// (which is what Latin 1 turns the bytes Windows 1252 leaves undefined into).
        static let deleteScalar: UInt32 = 0x7F
        static let lastC1ControlScalar: UInt32 = 0x9F

        static func isBinaryTell(_ scalar: Unicode.Scalar) -> Bool {
            isUnexpectedControl(scalar) || (deleteScalar ... lastC1ControlScalar).contains(scalar.value)
        }

        static let plausibleScalarRanges: [ClosedRange<UInt32>] = [
            0x09 ... 0x0A, 0x0D ... 0x0D, 0x20 ... 0x7E,
            0x0370 ... 0x03FF, 0x0400 ... 0x04FF, 0x0590 ... 0x05FF, 0x0600 ... 0x06FF,
            0x0900 ... 0x097F, 0x0E00 ... 0x0E7F, 0x3000 ... 0x30FF, 0x3400 ... 0x4DBF,
            0x4E00 ... 0x9FFF, 0xAC00 ... 0xD7AF, 0xFF00 ... 0xFFEF, 0x20000 ... 0x2FFFF,
        ]
    }
}
