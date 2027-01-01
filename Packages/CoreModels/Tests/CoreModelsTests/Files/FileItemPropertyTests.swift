@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct FileItemPropertyTests {
    private enum Constants {
        static let kinds = [FileItem.directoryKind, FileItem.unknownKind, TestKind.pdf, "image", "video"]
        static let readOnlyRules: [String?] = [nil, "access", "volume"]
        static let iterations = 4000
    }

    private enum Key: String {
        case name, path, dateModified, size, kind
    }

    private static func item(using rng: inout SplitMix64) -> FileItem {
        FileItem(
            name: FuzzStrings.random(using: &rng, maxLength: 20),
            path: FuzzStrings.random(using: &rng, maxLength: 20),
            dateModified: MockDate.date.addingTimeInterval(Double(rng.next() % 1_000_000)),
            size: Int64(bitPattern: rng.next()),
            kind: Constants.kinds[Int(rng.next() % UInt64(Constants.kinds.count))],
            supportsThumbnail: rng.next().isMultiple(of: 2),
            readOnly: Constants.readOnlyRules[Int(rng.next() % UInt64(Constants.readOnlyRules.count))]
        )
    }

    @Test("monkey test: any item survives the cache's encode and decode unchanged")
    func codableRoundTrip() throws {
        var rng = SplitMix64(seed: 0xF11E_C0DE)
        for _ in 0 ..< Constants.iterations {
            let item = Self.item(using: &rng)
            let decoded = try JSONDecoder().decode(FileItem.self, from: JSONEncoder().encode(item))
            #expect(decoded == item)
        }
    }

    @Test("monkey test: a null or missing size decodes as zero and any other size as itself")
    func sizeDecoding() throws {
        var rng = SplitMix64(seed: 0x5E1F_11CC)
        for index in 0 ..< Constants.iterations {
            let size = Int64(bitPattern: rng.next())
            var object: [String: Any] = [
                Key.name.rawValue: FuzzStrings.random(using: &rng, maxLength: 12),
                Key.path.rawValue: "",
                Key.dateModified.rawValue: Double(rng.next() % 1_000_000),
                Key.kind.rawValue: FileItem.unknownKind,
            ]
            switch index % 3 {
            case 0: object[Key.size.rawValue] = NSNull()
            case 1: break
            default: object[Key.size.rawValue] = NSNumber(value: size)
            }
            let data = try JSONSerialization.data(withJSONObject: object)
            let decoded = try JSONDecoder().decode(FileItem.self, from: data)
            #expect(decoded.size == (index % 3 == 2 ? size : 0))
        }
    }

    @Test("monkey test: changing one field keeps every other field, the access rule included")
    func changingKeepsOtherFields() {
        var rng = SplitMix64(seed: 0xC4A9_6E00)
        for _ in 0 ..< Constants.iterations {
            let item = Self.item(using: &rng)
            let other = Self.item(using: &rng)
            #expect(item.changing() == item)
            let renamed = item.changing(name: other.name)
            #expect(renamed.name == other.name)
            #expect(renamed.changing(name: item.name) == item)
            let moved = item.changing(path: other.path)
            #expect(moved.changing(path: item.path) == item)
            let saved = item.changing(dateModified: other.dateModified, size: other.size)
            #expect(saved.changing(dateModified: item.dateModified, size: item.size) == item)
        }
    }
}
