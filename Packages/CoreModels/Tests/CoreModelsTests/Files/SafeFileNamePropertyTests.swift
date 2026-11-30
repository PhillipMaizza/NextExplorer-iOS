@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct SafeFileNamePropertyTests {
    private enum Constants {
        static let fallback = "file"
        static let directory = URL(fileURLWithPath: "/private/var/sandbox/Downloads", isDirectory: true)
        static let pieces = ["..", ".", "/", "\\", "a", "é", "..\\", "../", "x.pdf"]
        static let iterations = 6000
    }

    private static func name(using rng: inout SplitMix64) -> String {
        guard rng.next().isMultiple(of: 2) else { return FuzzStrings.random(using: &rng, maxLength: 24) }
        let count = Int(rng.next() % 6)
        return (0 ..< count).map { _ in Constants.pieces[Int(rng.next() % UInt64(Constants.pieces.count))] }.joined()
    }

    @Test("monkey test: any name reduces to one component that stays inside the folder it is joined to")
    func componentNeverTraverses() {
        var rng = SplitMix64(seed: 0x5AFE_F11E)
        for _ in 0 ..< Constants.iterations {
            let raw = Self.name(using: &rng)
            let component = SafeFileName.component(raw, fallback: Constants.fallback)
            #expect(!component.isEmpty)
            #expect(!component.contains("/"))
            #expect(!component.contains("\\"))
            #expect(component != "." && component != "..")
            let joined = Constants.directory.appendingPathComponent(component).standardizedFileURL
            #expect(joined.deletingLastPathComponent() == Constants.directory.standardizedFileURL)
        }
    }

    @Test("monkey test: a reduced name is already safe and reduces to itself")
    func componentIsIdempotent() {
        var rng = SplitMix64(seed: 0x1DE0_9073)
        for _ in 0 ..< Constants.iterations {
            let component = SafeFileName.component(Self.name(using: &rng), fallback: Constants.fallback)
            #expect(SafeFileName.component(component, fallback: Constants.fallback) == component)
            #expect(SafeFileName.isSafeComponent(component))
        }
    }
}
